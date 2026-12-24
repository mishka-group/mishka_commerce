# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts do
  @moduledoc """
  The cart of a visitor and the way from it to an order. The blocks of the shop and its two endpoints ask here and nowhere else, so a page that
  was edited, a script and a plugin's block all meet the same rules.

      who = Who.of(site_id, assigns)
      %Shown{} = Carts.add(who, %{"variant_id" => id, "quantity" => "2"})
      %Shown{} = Carts.set(who, %{"variant_id" => id, "quantity" => "1"}, depth: :cart)

  Every press answers the whole cart as it is after it (`MishkaCommerce.Carts.Shown`), with a sentence that says what the press did. So a block
  draws what it is given, and a press that came too late, twice, or from a second tab shows what is true.

  **What a browser sends is a wish.** It names a variant, a number, a way and what was typed. The price, the tax, the stock, the discount and the
  currency are looked up at each press, and there is no name in it for whose cart it is: that is the key in their session, or their account.

  | A press | Its limit |
  |---|---|
  | any | 60 a minute, 10 of them to pay (`MishkaCommerce.Carts.Limits`) |
  | puts in | 50 different things, 999 of each |

  `sells?/1` is false while the store is paused, and while a page a buyer needs to get to the end is missing or not shown: a button nobody can finish
  with is worse than none.

  ## For the parts that follow

    * a left cart: `stage`, `updated_at`, `email` and `agreed_to` of `MishkaCommerce.Carts.Cart` say how far who came and whether they may be written to;
    * the account of a buyer: their cart is found by the account, and `Order.customer_id` is theirs from the press to pay on.

  ## Telemetry

    * `[:mishka_cms, :commerce_carts, :press]`, `%{count: 1}` with `%{site_id:, press:, outcome:}`: `:add`, `:set`, `:code`, `:write`, `:deliver` or
      `:pay`, and `:ok`, `:refused`, `:too_many` or `:old_page`. Nothing of a person and no amount.
  """

  alias MishkaCommerce.Carts.{
    Form,
    Goods,
    Limits,
    Places,
    Pricing,
    Rows,
    Shown,
    Who,
    Words
  }

  alias MishkaCommerce.{Pay, Storefront}
  alias MishkaCommerce.Storefront.Address

  @event [:mishka_cms, :commerce_carts, :press]
  @most Limits.units()
  @needed ["commerce:cart", "commerce:checkout", "commerce:thanks"]

  @typedoc "`depth:` is the page it is shown on, `all:` whether what lacks is said too, `said:` and `tone:` a sentence."
  @type opts :: [depth: :cart | :checkout, all: boolean(), said: String.t(), tone: atom()]

  @doc "The cart of `who` as it is now."
  @spec shown(Who.t() | nil, opts()) :: Shown.t() | nil
  def shown(who, opts \\ [])
  def shown(nil, _opts), do: nil

  def shown(%Who{} = who, opts) do
    who = Who.known(who)
    depth = Keyword.get(opts, :depth, :cart)
    cart = with %{} = cart <- Rows.open(who), do: Form.filled(cart, who)
    cart |> Pricing.of(who, depth) |> then(&Shown.of(cart, &1, who, opts))
  end

  @doc "How many units are in the cart, for its icon. One read of the rows alone."
  @spec units(Who.t() | nil) :: non_neg_integer()
  defdelegate units(who), to: Rows

  @doc "Puts `quantity` more of a variant in."
  @spec add(Who.t(), map(), opts()) :: Shown.t()
  def add(%Who{} = who, typed, opts \\ []) do
    pressed(who, :add, opts, fn ->
      with {:ok, id} <- variant(typed),
           :ok <- sold(who.site_id),
           quantity = max(quantity(typed) || 1, 1),
           %{} = line <- line(who, id, quantity + had(who, id)) do
        Rows.press(who, &put(&1, line, quantity))
      end
    end)
  end

  defp sold(site_id), do: if(paused = paused(site_id), do: {:refuse, paused}, else: :ok)

  defp had(who, id) do
    case Rows.open(who) do
      nil -> 0
      %{lines: lines} -> Enum.find_value(lines, 0, &(&1.variant_id == id && &1.quantity))
    end
  end

  defp line(who, id, quantity) do
    [line] = Goods.lines([%{variant_id: id, quantity: quantity}], who)

    case line do
      %{unit: nil} -> {:refuse, Words.said(:not_there)}
      %{trouble: "" <> sentence} -> {:refuse, sentence}
      line -> line
    end
  end

  defp put(%{lines: lines} = cart, line, more) do
    had = Enum.find(lines, &(&1.variant_id == line.variant_id))
    quantity = more + if(had, do: had.quantity, else: 0)

    cond do
      quantity > Limits.units() ->
        {:refuse, Words.said(:most_units)}

      had == nil and length(lines) >= Limits.lines() ->
        {:refuse, Words.said(:most_lines)}

      true ->
        :ok = Rows.hold!(cart, line.variant_id, quantity, %{name: line.name, price: line.unit})
        :touched
    end
  end

  @doc "Makes the cart hold `quantity` of a variant that is in it: 0 takes it out."
  @spec set(Who.t(), map(), opts()) :: Shown.t()
  def set(%Who{} = who, typed, opts \\ []) do
    pressed(who, :set, opts, fn ->
      with {:ok, id} <- variant(typed),
           quantity when is_integer(quantity) <- quantity(typed) do
        Rows.press(who, &changed(&1, id, quantity))
      else
        nil -> :same
        {:refuse, sentence} -> {:refuse, sentence}
      end
    end)
  end

  defp changed(%{lines: lines} = cart, id, quantity) do
    case Enum.find(lines, &(&1.variant_id == id)) do
      nil ->
        :same

      %{quantity: ^quantity} ->
        :same

      _line when quantity > @most ->
        {:refuse, Words.said(:most_units)}

      _line ->
        :ok = Rows.hold!(cart, id, quantity, %{})
        :touched
    end
  end

  defp variant(typed) do
    case Ash.Type.UUID.cast_input(typed["variant_id"], []) do
      {:ok, "" <> id} -> {:ok, id}
      _no_id -> {:refuse, Words.said(:not_there)}
    end
  end

  defp quantity(%{"quantity" => quantity}) when is_integer(quantity) and quantity >= 0,
    do: quantity

  defp quantity(%{"quantity" => "" <> text}) do
    case text |> Words.typed(12) |> Integer.parse() do
      {quantity, ""} when quantity >= 0 -> quantity
      _not_a_number -> nil
    end
  end

  defp quantity(_none), do: 1

  @doc "Puts a code on the cart, or takes it out with an empty one."
  @spec code(Who.t(), map(), opts()) :: Shown.t()
  def code(%Who{} = who, typed, opts \\ []) do
    code = Words.typed(typed["code"], 100)
    pressed(who, :code, opts, fn -> try_code(Who.known(who), code) end)
  end

  defp try_code(who, ""), do: written(who, %{code: nil, code_id: nil})

  defp try_code(who, code) do
    case Rows.open(who) do
      %{lines: [_ | _]} = cart -> cart |> Pricing.tried(who, code) |> taken(who, code)
      _empty -> {:refuse, Words.said(:empty)}
    end
  end

  defp written(who, changes), do: Rows.press(who, fn _cart -> {:write, changes} end)

  defp taken(%{code_id: nil, why_not: %{sentence: sentence}}, _who, _code),
    do: {:refuse, sentence}

  defp taken(%{code_id: id}, who, code),
    do: written(who, %{code: code, code_id: id})

  @doc "Keeps what the buyer typed: the contact, the address, a note and what they agree to."
  @spec write(Who.t(), map(), opts()) :: Shown.t()
  def write(%Who{} = who, typed, opts \\ []) do
    pressed(who, :write, [depth: :checkout] ++ opts, fn ->
      who = Who.known(who)
      Rows.press(who, &kept(&1, typed, who))
    end)
  end

  defp kept(cart, typed, who) do
    before = Form.filled(cart, who)
    contact = Form.contact(typed, before, news())

    place =
      Places.plain(
        if(is_map(typed["place"]), do: typed["place"], else: %{}),
        Places.written(before)
      )

    typed = if is_map(typed["place"]), do: Map.put(contact, :ship_to, place), else: contact

    changes =
      for {name, value} <- typed, value != Map.fetch!(cart, name), into: %{}, do: {name, value}

    if changes == %{} or same_place?(changes, cart),
      do: :same,
      else: {:write, Map.put(changes, :stage, stage(cart, changes))}
  end

  defp same_place?(%{ship_to: place} = changes, cart),
    do: map_size(changes) == 1 and place == Places.written(cart) and cart.ship_to != nil

  defp same_place?(_changes, _cart), do: false

  defp stage(%{stage: stage}, changes) do
    reached = if is_map_key(changes, :ship_to), do: :delivery, else: :contact
    order = [:cart, :contact, :delivery, :payment]
    Enum.max_by([stage, reached], fn one -> Enum.find_index(order, &(&1 == one)) end)
  end

  @doc "The words beside the box of the news, which are what is kept as agreed to."
  @spec news() :: String.t()
  def news, do: MishkaCmsCore.Runtime.Translations.translate("Send me news and offers by email")

  @doc "Picks how it is sent. Whether that is offered is looked at as the cart is priced, again and again."
  @spec deliver(Who.t(), map(), opts()) :: Shown.t()
  def deliver(%Who{} = who, typed, opts \\ []) do
    pressed(who, :deliver, [depth: :checkout] ++ opts, fn ->
      key = Words.typed(typed["delivery"], 130)

      Rows.press(who, fn
        %{delivery_key: ^key} -> :same
        _another -> {:write, %{delivery_key: key, stage: :delivery}}
      end)
    end)
  end

  ## A press

  defp pressed(who, press, opts, fun) do
    outcome = with :ok <- Limits.press(who), do: fun.()

    :telemetry.execute(@event, %{count: 1}, %{
      site_id: who.site_id,
      press: press,
      outcome: outcome(outcome)
    })

    shown(who, Keyword.merge(opts, told(outcome, press)))
  end

  @doc false
  def outcome({:ok, _cart}), do: :ok
  def outcome(:same), do: :ok
  def outcome(:too_many), do: :too_many
  def outcome({:error, :old_page}), do: :old_page
  def outcome(_refused), do: :refused

  @doc "What a press that ended so says."
  @spec told(term(), atom()) :: [said: String.t(), tone: atom()]
  def told({:ok, _cart}, :add), do: [said: Words.said(:in_cart), tone: :good]
  def told({:ok, %{code: nil}}, :code), do: [said: Words.said(:code_off), tone: :good]
  def told({:ok, _cart}, :code), do: [said: Words.said(:code_on), tone: :good]
  def told({:ok, _cart}, :set), do: [said: Words.said(:changed), tone: :good]
  def told({:ok, _cart}, _quiet), do: []
  def told(:same, _press), do: []
  def told(:too_many, _press), do: [said: Words.said(:too_fast), tone: :bad]
  def told({:error, :old_page}, _press), do: [said: Words.said(:old_page), tone: :bad]
  def told({:refuse, sentence}, _press), do: [said: sentence, tone: :bad]
  def told({:error, _wrong}, _press), do: [said: Words.said(:again), tone: :bad]

  ## Whether anything is sold

  @doc "Whether a visitor can buy here from the first press to the last page."
  @spec sells?(String.t()) :: boolean()
  def sells?(site_id), do: paused(site_id) == nil

  @doc "Why nothing can be bought now, for a visitor, or nil."
  @spec paused(String.t()) :: String.t() | nil
  def paused(site_id) do
    cond do
      sentence = Storefront.paused(site_id) -> sentence
      missing(site_id) != [] -> Words.said(:no_checkout)
      true -> nil
    end
  end

  @doc """
  The pages a buyer needs that are missing or not shown, by their record. None while all is well. It is read from memory. A page a seller took a
  block off is the matter of the site's check (`MishkaCommerce.Hooks.Doctor`): they may have put one of their own in its place, so nothing is
  stopped for it.
  """
  @spec missing(String.t()) :: [String.t()]
  def missing(site_id), do: Enum.filter(@needed, &(Address.path(site_id, &1, nil) == :error))

  @doc "Whether the store has a way to be paid now."
  @spec payable?(String.t()) :: boolean()
  def payable?(site_id), do: Pay.ways(site_id) != []
end
