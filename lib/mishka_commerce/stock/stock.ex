# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock do
  @moduledoc """
  What a cart, an order, a shipment and a return do to the stock. Each is one call:

  | Call | Who | What |
  |---|---|---|
  | `hold/3` | a checkout starts, or its cart changed | keeps the units for some minutes |
  | `extend/3` | the payment needs longer | gives the checkout more time |
  | `take/3` | the order is placed | makes them the order's |
  | `retake/3` | an order is changed, or part of it is canceled | the order keeps other units |
  | `release/2` | the buyer left, or the order is canceled | gives them back |
  | `ship/3` | a parcel is handed over | takes them off the shelf |
  | `unship/2` | a parcel is taken back before it left | puts them back, still the order's |
  | `put_back/3` | a return came in | puts them on the shelf |

  A line is `%{variant_id:, quantity:}`, a set too: its parts are what moves
  (`MishkaCommerce.Stock.Units`). What nobody counts needs no unit and is never refused. A test order calls none
  of this.

  ## What each call promises

    * **All or nothing.** Every call runs in one transaction, or in the caller's. When something is short
      nothing of it stands, and `{:error, %MishkaCommerce.Stock.Short{}}` names the variants, without a number.
      Inside the caller's transaction that error means rolling back: Ash does it when an action's hook
      returns it.
    * **Never more than there is.** One atomic update per level says there is enough, and the database
      refuses more held than on the shelf (ADR 0006).
    * **No deadlock.** The hold's row is locked first, then the levels by `variant_id`, then `location_id`, and last the
      products (`MishkaCommerce.Catalogue.OnSale`). Lock the cart, the order and the customer before you call, and make one
      call in a transaction.
    * **Safe to run again.** `hold/3` keeps what the lines say, however often it is asked. `take/3` of an order
      that has its hold, `ship/3` of a parcel that left, `put_back/3` of a return that is in, and `release/2`
      of what is over change nothing and answer `:ok`.

  ## A payment that comes as the time runs out

  `take/3`, `release/2` and the job that ends a hold all update the one row of the hold where it still is
  `held`, so one of them wins. When the payment wins, the job finds nothing to end. When the clock wins, the
  units are on the shelf again and `take/3` holds them anew; that fails with `Short` only when somebody else
  took the last of them in between, and the order is then one that a person looks at. A hold whose time is
  over but that no job has ended yet is still the buyer's.

  ## Telemetry

    * `[:mishka_cms, :commerce_stock, :held]`, `%{units:}`: a checkout or an order got its units;
    * `[:mishka_cms, :commerce_stock, :hold_refused]`, `%{variants:}`: there was not enough;
    * `[:mishka_cms, :commerce_stock, :hold_expired]`, `%{variants:}`: the clock ended a hold;
    * `[:mishka_cms, :commerce_stock, :crossed]`, `%{units:}`, with `from:` and `to:`: a variant went from in
      stock to low or sold out, or back.

  Each has the store's `site_id` in its metadata.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Ash.Expr, only: [expr: 1]
  require Ash.Query

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Catalogue.OnSale
  alias MishkaCommerce.Events
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Resources.Changes.Ask
  alias MishkaCommerce.Settings

  alias MishkaCommerce.Stock.{
    BackInStockRequest,
    Hold,
    HoldLine,
    Keep,
    Ledger,
    Levels,
    Places,
    Short,
    Signals
  }

  alias MishkaCommerce.Stock.{Shelf, StockLevel, StockMove, Units}
  alias MishkaCommerce.Store.{Mailbox, Mailboxes}

  @tables [Hold, HoldLine, StockLevel, StockMove]
  @held [:mishka_cms, :commerce_stock, :held]
  @refused [:mishka_cms, :commerce_stock, :hold_refused]

  @typedoc "What a visitor is told."
  @type note :: :in_stock | :few_left | :sold_out | :pre_order | :tell_me

  ## A checkout and its order

  @doc """
  Keeps the units of the lines for the checkout of the cart `cart:`, instead of what it kept before, and starts
  its time again: the store's `commerce.stock.hold_minutes`, or `minutes:` for a payment that needs longer.

      Stock.hold(cart.lines, site_id, cart: cart.id)
      #=> {:ok, %Hold{state: :held, expires_at: ~U[...]}}
  """
  @spec hold([Units.line()], String.t(), keyword()) :: {:ok, Hold.t()} | {:error, term()}
  def hold(lines, site_id, opts) do
    cart_id = Keyword.fetch!(opts, :cart)
    minutes = opts[:minutes] || Settings.get("commerce.stock.hold_minutes", site_id)
    until = DateTime.add(DateTime.utc_now(), minutes, :minute)
    wanted = Units.of(lines, site_id)

    in_one(wanted, site_id, fn ->
      hold = open(:system_hold, %{cart_id: cart_id, expires_at: until}, site_id)
      before = Map.keys(Keep.kept(hold, site_id))

      with %Hold{} = hold <- settled(hold, wanted, site_id) do
        OnSale.of_variants(Enum.uniq(before ++ Map.keys(wanted)), site_id)
        hold
      end
    end)
  end

  @doc """
  Gives a checkout time until `until`, such as the end of the provider's own session. `:gone` when its hold is
  over: `hold/3` it again.
  """
  @spec extend(String.t(), String.t(), DateTime.t()) :: :ok | :gone
  def extend(cart_id, site_id, until) do
    Hold
    |> Ash.Query.filter(cart_id == ^cart_id and state == :held)
    |> one(:system_extend, %{expires_at: until}, site_id)
    |> case do
      %Hold{} -> :ok
      nil -> :gone
    end
  end

  @doc """
  Makes the units of the lines the order's, `order:`: what its cart holds, `cart:`, and whatever is missing
  of it. An order made by hand has no cart. Nothing but the order gives them back after this.
  """
  @spec take([Units.line()], String.t(), keyword()) :: {:ok, Hold.t()} | {:error, term()}
  def take(lines, site_id, opts) do
    order_id = Keyword.fetch!(opts, :order)
    cart_id = opts[:cart]
    wanted = Units.of(lines, site_id)

    in_one(wanted, site_id, fn ->
      with nil <- of_order(order_id, site_id),
           %Hold{} = hold <- given(cart_id, order_id, site_id),
           %Hold{} = hold <- settled(hold, wanted, site_id) do
        Signals.look(Map.keys(wanted), site_id)
        hold
      end
    end)
  end

  @doc "Makes an order keep the units of these lines, all it still has to send, instead of what it kept."
  @spec retake([Units.line()], String.t(), keyword()) :: {:ok, Hold.t()} | {:error, term()}
  def retake(lines, site_id, opts) do
    order_id = Keyword.fetch!(opts, :order)
    wanted = Units.of(lines, site_id)

    in_one(wanted, site_id, fn ->
      hold = again(of_order(order_id, site_id), order_id, site_id)
      before = Map.keys(Keep.kept(hold, site_id))

      with %Hold{} = hold <- settled(hold, wanted, site_id) do
        Signals.look(Enum.uniq(before ++ Map.keys(wanted)), site_id)
        hold
      end
    end)
  end

  defp again(nil, order_id, site_id),
    do: open(:system_hold_taken, %{order_id: order_id}, site_id)

  defp again(%Hold{state: :taken} = hold, _order_id, _site_id), do: hold
  defp again(%Hold{} = hold, _order_id, site_id), do: step!(hold, :system_reopen, site_id)

  @doc "Gives back what a checkout (`cart:`) or an order (`order:`) keeps. What was shipped is gone."
  @spec release(String.t(), keyword()) :: :ok | {:error, term()}
  def release(site_id, [{owner, id}]) when owner in [:cart, :order] do
    case Ash.transact(@tables, fn -> owner |> ended(id, site_id) |> gives_back(owner, site_id) end) do
      {:ok, :ok} -> :ok
      {:error, error} -> {:error, error}
    end
  end

  defp gives_back(nil, _owner, _site_id), do: :ok

  defp gives_back(hold, owner, site_id) do
    ids = Keep.give_all(hold, site_id)
    if owner == :order, do: Signals.look(ids, site_id), else: OnSale.of_variants(ids, site_id)
  end

  defp ended(:cart, id, site_id),
    do: Hold |> Ash.Query.filter(cart_id == ^id and state == :held) |> end_it(site_id)

  defp ended(:order, id, site_id),
    do: Hold |> Ash.Query.filter(order_id == ^id and state == :taken) |> end_it(site_id)

  defp end_it(query, site_id), do: one(query, :system_release, %{}, site_id)

  ## Out of the shop and back

  @doc """
  Takes the units of the lines, which the order keeps, off the shelf: the parcel `shipment:` was handed over.
  What is on the shelf for the order goes first, then what it bought ahead, from wherever units are free.
  `actor_id:` is who did it.
  """
  @spec ship([Units.line()], String.t(), keyword()) :: {:ok, [StockMove.t()]} | {:error, term()}
  def ship(lines, site_id, opts) do
    order_id = Keyword.fetch!(opts, :order)
    source = {"shipment", Keyword.fetch!(opts, :shipment)}
    wanted = Units.of(lines, site_id)

    in_one(wanted, site_id, fn ->
      hold = of_order(order_id, site_id)

      case Ledger.of_source(source, site_id) do
        [] -> shipped(hold, wanted, source |> Ledger.next(site_id) |> facts(opts), site_id)
        moves -> moves
      end
    end)
  end

  @doc "Whether `ship/3` would find every unit, in the transaction that ships them: it holds the shelves until then."
  @spec enough?([Units.line()], String.t(), keyword()) :: boolean()
  def enough?(lines, site_id, opts), do: missing(lines, site_id, opts) == []

  @doc "The variants `ship/3` would not find every unit of, asked like `enough?/3`: for who has to say which, inside a transaction that goes on."
  @spec missing([Units.line()], String.t(), keyword()) :: [String.t()]
  def missing(lines, site_id, opts) do
    wanted = Units.of(lines, site_id)
    hold = opts |> Keyword.fetch!(:order) |> of_order(site_id)

    cond do
      wanted == %{} -> []
      is_nil(hold) or hold.state != :taken -> Map.keys(wanted)
      true -> for {id, :short} <- parts(hold, wanted, site_id), do: id
    end
  end

  defp parts(hold, wanted, site_id) do
    kept = Keep.kept(hold, site_id)
    levels = wanted |> Map.keys() |> Levels.read(site_id, true)

    for {id, %{units: units}} <- Enum.sort(wanted),
        do: {id, out(units, kept[id] || %{}, levels[id] || [])}
  end

  defp shipped(hold, wanted, _facts, _site_id)
       when map_size(wanted) > 0 and (is_nil(hold) or hold.state != :taken),
       do: {:short, Map.keys(wanted)}

  defp shipped(_hold, wanted, _facts, _site_id) when wanted == %{}, do: []

  defp shipped(hold, wanted, facts, site_id) do
    kept = Keep.kept(hold, site_id)
    parts = parts(hold, wanted, site_id)

    with [] <- for({id, :short} <- parts, do: id),
         {:ok, moves} <-
           parts |> Enum.flat_map(&entries/1) |> Ledger.write(facts, site_id) do
      left = for {id, %{lines: lines}} <- parts, {place, units} <- lines, do: {id, place, units}
      keep_left(hold, left, kept, site_id)
      Signals.look(Map.keys(wanted), site_id)
      moves
    else
      {:short, id} -> {:short, [id]}
      ids -> {:short, ids}
    end
  end

  defp out(units, kept, levels) do
    {here, ahead} =
      Enum.split_with(Enum.sort(kept), fn {{_place, ahead?}, _units} -> not ahead? end)

    {here, left} = some_of(here, units)
    {ahead, left} = some_of(ahead, left)
    sold = Enum.sum_by(ahead, &elem(&1, 1))
    {shelves, missing} = levels |> Enum.map(&{&1, &1.on_shelf - &1.held}) |> some_of(sold)

    case left + missing do
      0 -> %{lines: here ++ ahead, shelves: by_place(here, ahead, shelves)}
      _short -> :short
    end
  end

  defp some_of(from, units) do
    {taken, left} =
      Enum.map_reduce(from, units, fn {place, has}, left ->
        some = has |> min(left) |> max(0)
        {{place, some}, left - some}
      end)

    {Enum.reject(taken, &(elem(&1, 1) == 0)), left}
  end

  defp by_place(here, ahead, shelves) do
    Enum.map(here, fn {{id, false}, units} -> {id, %{on_shelf: -units, held: -units}} end)
    |> Kernel.++(Enum.map(ahead, fn {{id, true}, units} -> {id, %{pre_ordered: -units}} end))
    |> Kernel.++(
      Enum.map(shelves, fn {level, units} -> {level.location_id, %{on_shelf: -units}} end)
    )
    |> Enum.reduce(%{}, fn {id, by}, places ->
      Map.update(places, id, by, &Map.merge(&1, by, fn _counter, one, two -> one + two end))
    end)
  end

  defp entries({id, %{shelves: shelves}}) do
    for {location_id, by} <- shelves do
      {units, by} = Map.pop(by, :on_shelf, 0)
      %{variant_id: id, location_id: location_id, kind: :sold, quantity: units, by: by}
    end
  end

  defp keep_left(hold, gone, kept, site_id) do
    gone
    |> Enum.map(fn {id, {location_id, ahead?} = place, units} ->
      %{
        hold_id: hold.id,
        variant_id: id,
        location_id: location_id,
        ahead: ahead?,
        quantity: kept[id][place] - units
      }
    end)
    |> Keep.lines(site_id)

    if Keep.kept(hold, site_id) == %{}, do: step!(hold, :system_send, site_id)
  end

  @doc """
  Puts back what a parcel took, `shipment:`, for the order `order:` it is still of. What was undone is not among
  the moves of its source, so a second time there is nothing to put back.
  """
  @spec unship(String.t(), keyword()) :: {:ok, [StockMove.t()]} | {:error, term()}
  def unship(site_id, opts) do
    source = {"shipment", Keyword.fetch!(opts, :shipment)}
    order_id = Keyword.fetch!(opts, :order)

    Ash.transact(@tables, fn ->
      hold = of_order(order_id, site_id)

      source
      |> Ledger.of_source(site_id)
      |> back(hold, order_id, facts(source, opts), site_id)
    end)
  end

  defp back([], _hold, _order_id, _facts, _site_id), do: []

  defp back(moves, hold, order_id, facts, site_id),
    do: hold |> again(order_id, site_id) |> back(moves, facts, site_id)

  defp back(hold, [%{group_id: group_id} | _others] = moves, facts, site_id) do
    entries =
      Enum.map(moves, fn move ->
        units = -move.quantity

        %{
          variant_id: move.variant_id,
          location_id: move.location_id,
          kind: :sold,
          quantity: units,
          by: %{held: units}
        }
      end)

    facts = Map.merge(facts, %{undoes_id: group_id, source_type: nil, source_id: nil})
    kept = Keep.kept(hold, site_id)

    with {:ok, undone} <- Ledger.write(entries, facts, site_id) do
      undone
      |> Enum.map(fn move ->
        %{
          hold_id: hold.id,
          variant_id: move.variant_id,
          location_id: move.location_id,
          ahead: false,
          quantity:
            move.quantity +
              (kept |> Map.get(move.variant_id, %{}) |> Map.get({move.location_id, false}, 0))
        }
      end)
      |> Keep.lines(site_id)

      undone |> Enum.map(& &1.variant_id) |> Signals.look(site_id)
      undone
    end
  end

  @doc """
  Puts what came back on the shelf of the Shop, or of `location_id:`. `source:` is what it came by, such as
  `{"return", id}`, and puts it back once. Units that can't be sold again are not put back.
  """
  @spec put_back([Units.line()], String.t(), keyword()) ::
          {:ok, [StockMove.t()]} | {:error, term()}
  def put_back(lines, site_id, opts) do
    source = Keyword.fetch!(opts, :source)
    wanted = Units.of(lines, site_id)

    in_one(wanted, site_id, fn ->
      place = opts[:location_id] || Places.main(site_id).id
      entries = for {id, %{units: units}} <- wanted, do: returned(id, place, units)

      with [] <- Ledger.of_source(source, site_id),
           {:ok, moves} <- Ledger.write(entries, facts(source, opts), site_id) do
        Signals.look(Map.keys(wanted), site_id)
        moves
      end
    end)
  end

  @doc "Takes what `put_back/3` put on the shelf as the group `group_id` off it again. Refused once it is sold or held."
  @spec take_back(String.t(), String.t(), keyword()) :: {:ok, [StockMove.t()]} | {:error, term()}
  def take_back(group_id, site_id, opts) do
    facts = %{actor_id: opts[:actor_id], note: opts[:note], group_id: Ash.UUIDv7.generate()}

    Ash.transact(@tables, fn ->
      case Ledger.undo(group_id, facts, site_id) do
        {:ok, moves} ->
          moves |> Enum.map(& &1.variant_id) |> Signals.look(site_id)
          moves

        {:error, _field, sentence} ->
          {:error, InvalidChanges.exception(fields: [:state], message: sentence)}
      end
    end)
  end

  defp returned(id, place, units),
    do: %{variant_id: id, location_id: place, kind: :returned, quantity: units}

  defp facts({type, id}, opts) do
    %{
      source_type: type,
      source_id: id,
      actor_id: opts[:actor_id],
      note: opts[:note],
      group_id: Ash.UUIDv7.generate()
    }
  end

  ## The hold's row

  defp in_one(wanted, site_id, fun) do
    Ash.transact(@tables, fn ->
      case fun.() do
        {:short, ids} -> {:error, Short.exception(variant_ids: List.wrap(ids))}
        done -> done
      end
    end)
    |> told(wanted, site_id)
  end

  defp told({:ok, %Hold{}} = done, wanted, site_id) do
    units = wanted |> Map.values() |> Enum.sum_by(& &1.units)
    :telemetry.execute(@held, %{units: units}, %{site_id: site_id})
    done
  end

  defp told({:error, error}, _wanted, site_id) do
    case short(error) do
      nil ->
        {:error, error}

      %Short{variant_ids: ids} = short ->
        :telemetry.execute(@refused, %{variants: length(ids)}, %{
          site_id: site_id,
          variant_ids: ids
        })

        {:error, short}
    end
  end

  defp told(done, _wanted, _site_id), do: done

  defp short(%Short{} = short), do: short
  defp short(%{errors: errors}) when is_list(errors), do: Enum.find(errors, &is_struct(&1, Short))
  defp short(_other), do: nil

  defp settled(hold, wanted, site_id) do
    with :ok <- Keep.settle(hold, wanted, site_id), do: hold
  end

  defp open(action, given, site_id) do
    Hold
    |> Ash.Changeset.for_create(action, given, tenant: site_id, authorize?: false)
    |> Ash.create!()
  end

  defp given(cart_id, order_id, site_id) do
    with nil <- held(cart_id, order_id, site_id) do
      case open(:system_hold_taken, %{cart_id: cart_id, order_id: order_id}, site_id) do
        %Hold{state: :taken} = hold -> hold
      end
    end
  end

  defp held(nil, _order_id, _site_id), do: nil

  defp held(cart_id, order_id, site_id) do
    Hold
    |> Ash.Query.filter(cart_id == ^cart_id and state == :held)
    |> one(:system_take, %{order_id: order_id}, site_id)
  end

  defp of_order(order_id, site_id) do
    Hold
    |> Ash.Query.filter(order_id == ^order_id)
    |> Ash.Query.lock(:for_update)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp step!(hold, action, site_id) do
    hold
    |> Ash.Changeset.for_update(action, %{}, tenant: site_id, authorize?: false)
    |> Ash.update!()
  end

  defp one(query, action, given, site_id) do
    %{records: records} =
      Ash.bulk_update!(query, action, given,
        strategy: :atomic,
        return_records?: true,
        notify?: true,
        tenant: site_id,
        authorize?: false
      )

    List.first(records)
  end

  ## What is left

  @doc "The units of each variant that can be sold now, never below nothing, in one query. For the server alone."
  @spec free([String.t()], String.t()) :: %{String.t() => non_neg_integer()}
  def free(variant_ids, site_id) do
    levels = Levels.read(variant_ids, site_id)

    for id <- variant_ids, into: %{} do
      free = levels |> Map.get(id, []) |> Levels.free() |> max(0)
      {id, free}
    end
  end

  @doc """
  The variants of `lines` a buyer cannot have as many of as they ask, by the `variant_id` of the line: a set is named when one of its
  parts is short. What the checkout of the cart `cart:` holds already is theirs. A look that takes nothing, for a cart that is shown;
  only `hold/3` promises.
  """
  @spec lacking([Units.line()], String.t(), keyword()) :: [String.t()]
  def lacking(lines, site_id, opts \\ []) do
    each = Units.by_line(lines, site_id)

    short =
      opts[:cart] |> held_by(site_id) |> Keep.lacking(Units.together(each), site_id)

    for {line, wanted} <- Enum.zip(lines, each),
        Enum.any?(wanted, fn {id, _units} -> id in short end),
        do: line.variant_id
  end

  defp held_by(nil, _site_id), do: nil

  defp held_by(cart_id, site_id) do
    Hold
    |> Ash.Query.filter(cart_id == ^cart_id and state == :held)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  @doc """
  What a visitor is told of each variant, and all they are told: `:in_stock`, `:few_left` when the store says so
  (`commerce.stock.say_few_left`) and the variant is low, or `:sold_out`, which is `:pre_order` or `:tell_me`
  where the product offers it. It is worked out here and never a field to filter or sort by, so no question
  about it finds out the number.
  """
  @spec notes([String.t()], String.t()) :: %{String.t() => note()}
  def notes(variant_ids, site_id) do
    few? = Settings.get("commerce.stock.say_few_left", site_id)

    Shelf
    |> Ash.Query.filter(id in ^variant_ids)
    |> Ash.Query.select([:id])
    |> Ash.Query.load([:state, :sold_out_way])
    |> Ash.Query.calculate(:counted, :boolean, expr(product.count_stock))
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.id, note(&1, few?)})
  end

  defp note(%{calculations: %{counted: false}}, _few?), do: :in_stock
  defp note(%{state: :low}, true), do: :few_left
  defp note(%{state: :sold_out, sold_out_way: way}, _few?) when way != :stop, do: way

  defp note(%{state: :sold_out}, _few?), do: :sold_out
  defp note(_shelf, _few?), do: :in_stock

  @doc "Whether variants are held at a checkout, in an order, or on a shelf, for `MishkaCommerce.Catalogue.Holds`."
  @spec keeps([String.t()], String.t()) :: :ok | {:refuse, String.t()}
  def keeps(variant_ids, site_id) do
    StockLevel
    |> Ash.Query.filter(variant_id in ^variant_ids)
    |> Ash.aggregate!(
      [
        {:held, :sum, [field: :held]},
        {:ahead, :sum, [field: :pre_ordered]},
        {:shelf, :sum, [field: :on_shelf]}
      ],
      tenant: site_id,
      authorize?: false
    )
    |> kept()
  end

  defp kept(%{held: held, ahead: ahead, shelf: shelf}) do
    case {(held || 0) + (ahead || 0), shelf || 0} do
      {0, 0} -> :ok
      {0, _units} -> {:refuse, dgettext_noop("errors", "still has units on the shelf")}
      {_units, _shelf} -> {:refuse, dgettext_noop("errors", "is held by a buyer")}
    end
  end

  ## Buyers who wait

  @doc """
  Whom to write to about a back in stock request, read as the email leaves: the address, the language, the variant,
  the `key` of the link that confirms it and the `stop_key` of the link that stops every such email. `:silent` when
  it is gone or its owner stopped.
  """
  @spec letter(String.t(), String.t()) :: {:ok, map()} | :silent
  def letter(request_id, site_id) do
    BackInStockRequest
    |> Ash.Query.filter(id == ^request_id and is_nil(mailbox.stopped_at))
    |> Ash.Query.load(:mailbox)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      nil ->
        :silent

      request ->
        facts = Map.take(request, [:email, :language, :variant_id, :state, :key])
        {:ok, Map.put(facts, :stop_key, request.mailbox.key)}
    end
  end

  @doc """
  Forgets what an address waits for, as its owner is erased from the store. That they stopped the emails is kept as
  a hash, so nobody writes to them again.
  """
  @spec forget_buyer(String.Chars.t(), String.t()) :: :ok | {:error, term()}
  def forget_buyer(email, site_id) do
    with {:ok, :ok} <-
           Ash.transact([Mailbox, BackInStockRequest], fn ->
             %{id: box_id} = box = Mailboxes.open(email, site_id)

             BackInStockRequest
             |> Ash.Query.filter(mailbox_id == ^box_id)
             |> Ash.bulk_destroy!(:system_forget, %{},
               strategy: :atomic,
               tenant: site_id,
               authorize?: false
             )

             Mailboxes.forget(box)
           end),
         do: :ok
  end

  ## By hand, many at once

  @doc """
  Saves a count of the shelf: `%{id:, units:, seen:}` for each variant that changed, `seen` the number it was
  counted from. With `place:` in `opts`, a place of the store as `%{id:, name:}`, the numbers are of that place alone; without
  one, of every place together. All of it or none, in one transaction and under one `group_id`, so it is undone together. The
  plugins are asked once, about all of them. The errors have the variant's id as their path: `rollback_on_error?` is
  off for each row, so its refusal comes back here, and it still ends the transaction.
  """
  @spec count([map()], keyword()) :: {:ok, String.t()} | {:error, Ash.Error.t()}
  def count(rows, opts) do
    ids = Enum.map(rows, & &1.id)
    {place, opts} = Keyword.pop(opts, :place)
    {note, opts} = Keyword.pop_lazy(opts, :note, fn -> count_note(opts[:tenant], place) end)
    actor = opts[:actor]
    given = counted(note, place)
    asked = Map.merge(given, %{variant_ids: ids, actor_id: actor && actor.id})
    group_id = Ash.UUIDv7.generate()

    with {:ok, context} <-
           Ask.ask(Events.stock_before_move(), %{move: asked}, opts[:tenant], :units),
         opts = Keyword.put(opts, :context, Map.put(context, :stock_group_id, group_id)),
         {:ok, :ok} <- Ash.transact(@tables, fn -> count_all(rows, ids, given, opts) end) do
      {:ok, group_id}
    else
      {:error, errors} -> {:error, Ash.Error.to_error_class(errors)}
    end
  end

  @doc "Undoes a count or a change by hand, named by its `group_id`, as the person of `opts`. Once."
  @spec undo(String.t(), keyword()) :: {:ok, StockMove.t()} | {:error, term()}
  def undo(group_id, opts) do
    StockMove
    |> Ash.Query.for_read(:read, %{}, opts)
    |> Ash.Query.filter(group_id == ^group_id)
    |> Ash.Query.sort(id: :asc)
    |> Ash.Query.limit(1)
    |> Ash.read_one(not_found_error?: true)
    |> case do
      {:ok, move} -> MishkaCommerce.undo_stock_move(move, opts)
      {:error, error} -> {:error, error}
    end
  end

  defp counted(note, nil), do: %{way: :set, kind: :counted, note: note}
  defp counted(note, %{id: id}), do: Map.put(counted(note, nil), :location_id, id)

  defp count_note(site_id, nil),
    do: Localized.plain("default", gettext_noop("Shelf count of {$day}"), day: day(site_id))

  defp count_note(site_id, %{name: name}) do
    message = gettext_noop("Shelf count of {$day}, {$place}")
    Localized.plain("default", message, day: day(site_id), place: name)
  end

  defp day(site_id), do: site_id |> TimeZones.today() |> Localized.date()

  defp count_all(rows, ids, given, opts) do
    shelves = Shelf |> Ash.Query.filter(id in ^ids) |> Ash.read!(opts) |> Map.new(&{&1.id, &1})
    opts = Keyword.put(opts, :rollback_on_error?, false)

    rows
    |> Enum.sort_by(& &1.id)
    |> Enum.reduce_while(:ok, fn row, :ok ->
      counted = Map.merge(given, %{units: row.units, seen: row[:seen]})

      case MishkaCommerce.change_stock(Map.fetch!(shelves, row.id), counted, opts) do
        {:ok, _shelf} -> {:cont, :ok}
        {:error, %{errors: errors}} -> {:halt, {:error, Ash.Error.set_path(errors, [row.id])}}
      end
    end)
    |> then(&with(:ok <- &1, do: Signals.look(ids, opts[:tenant])))
  end
end
