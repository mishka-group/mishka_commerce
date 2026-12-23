# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Moves do
  @moduledoc """
  What the pages Products and One product do to products, one or up to a hundred at once: set live, take back to a draft,
  hide, archive, bring back, and a draft copy.

  Each product is read again as the person who pressed and changed in its own store, so a master on All stores changes
  each row where it lives, and an id of another store finds nothing. Those that are refused stop no other, and a toast
  names them and why.

  A toast's Undo (`undo/2`) takes back only its own change: a product somebody changed since stays as it is.

  ## From the table

  The bulk actions of `MishkaCommerce.Catalogue.Fragments.ProductAdmin` hand the page
  `{:products_picked, move, ids}`, with the ids of the rows the table shows when every row is picked, or
  `{:products_picked, move, :too_many}`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.LiveView, only: [push_navigate: 2]

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.Ask
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.Helpers.Names
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Helpers.{Bidi, Reader}
  alias MishkaCommerceWeb.Shared.{Pages, Refusal}
  alias MishkaGervaz.Table.Web.{DataLoader, Events}
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.Socket

  require Ash.Query

  @most 100
  @moves %{
    "product_publish" => :publish,
    "product_unpublish" => :unpublish,
    "product_hide" => :hide,
    "product_restore" => :restore
  }

  @typedoc "A move of the status (`MishkaCommerce.Catalogue.each_product/3`)."
  @type move :: :publish | :unpublish | :hide | :archive | :restore

  @doc "How many products one press may change."
  @spec most() :: pos_integer()
  def most, do: @most

  ## For the table

  @doc "Whether the table shows the archived products."
  @spec archived?(map()) :: boolean()
  def archived?(%{filter_values: %{state: "archived"}}), do: true
  def archived?(_state), do: false

  @doc "Whether the product editor is there to lead to."
  @spec editor?() :: boolean()
  def editor?, do: is_binary(Pages.path("/commerce/products/:id/edit"))

  @doc false
  def picked_publish(ids, state), do: picked(:publish, ids, state)
  @doc false
  def picked_unpublish(ids, state), do: picked(:unpublish, ids, state)
  @doc false
  def picked_hide(ids, state), do: picked(:hide, ids, state)
  @doc false
  def picked_archive(ids, state), do: picked(:archive, ids, state)
  @doc false
  def picked_restore(ids, state), do: picked(:restore, ids, state)
  @doc false
  def picked_collection(ids, state), do: picked(:collection, ids, state)
  @doc false
  def picked_export(ids, state), do: picked(:export, ids, state)

  @doc "The question before the `count` picked products are archived. The table may not know how many they are."
  @spec archive_title(pos_integer() | nil) :: String.t()
  def archive_title(nil), do: gettext("Archive every product the list shows?")

  def archive_title(count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{Archive {$count} product?}}\n* {{Archive {$count} products?}}",
        count: count
      )

  # Products that are moved are no longer picked; the page draws their rows again (`run/3`).
  defp picked(move, ids, state) do
    ids = few(shown(ids, state))
    send(self(), {:products_picked, move, ids})
    {:ok, if(move == :export or ids == :too_many, do: state, else: Events.clear_selection(state))}
  end

  defp few(ids) when length(ids) > @most, do: :too_many
  defp few(ids), do: ids

  defp shown(ids, _state) when is_list(ids), do: ids
  defp shown(:all, state), do: shown({:all_except, []}, state)

  defp shown({:all_except, but}, %{current_user: user} = state) do
    state
    |> DataLoader.read_query()
    |> Ash.Query.unset([:load, :sort])
    |> Ash.Query.filter(id not in ^but)
    |> Ash.Query.select([:id, :site_id])
    |> Ash.Query.limit(@most + 1)
    |> Ash.Query.for_read(
      Reader.action(user.site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
    |> Ash.read!()
    |> Enum.map(& &1.id)
  end

  ## For the page

  @doc "The store the products `ids` are of, or `:several` when they are of more than one, or `:none`."
  @spec store([String.t()], map()) :: String.t() | :several | :none
  def store(ids, user) do
    case ids |> read(user) |> Map.values() |> Enum.map(& &1.site_id) |> Enum.uniq() do
      [site_id] -> site_id
      [] -> :none
      _more -> :several
    end
  end

  @doc """
  Answers a row action's event of the table (`product_publish`, `product_archive`, ...) on the product `id`.
  """
  @spec event(Socket.t(), String.t(), String.t()) :: Socket.t()
  def event(socket, "product_archive", id), do: ask(socket, :archive, id)
  def event(socket, "product_duplicate", id), do: duplicate(socket, id)

  def event(socket, "product_edit", id) do
    case Pages.path("/commerce/products/:id/edit", id: id) do
      nil -> socket
      path -> push_navigate(socket, to: path)
    end
  end

  def event(socket, event, id) when is_map_key(@moves, event),
    do: run(socket, @moves[event], [id])

  def event(socket, _another, _id), do: socket

  @doc "Asks before a product is put away or taken off the site, then does it."
  @spec ask(Socket.t(), :archive | :unpublish | :duplicate, String.t()) :: Socket.t()
  def ask(%{assigns: %{current_user: user}} = socket, move, id) do
    case Map.values(read([id], user)) do
      [product] -> Ask.ask(socket, question(move, name(product)), nil, &answered(&1, move, id))
      [] -> gone(socket)
    end
  end

  defp answered(socket, :duplicate, id), do: duplicate(socket, id)
  defp answered(socket, move, id), do: run(socket, move, [id])

  defp question(:archive, name) do
    [
      title: gettext("Archive {$name}?", name: name),
      body:
        gettext(
          "It leaves the site and the lists. Orders keep their lines, the stock numbers stay, and you can bring it back from the Archived tab."
        ),
      tone: :warn,
      confirm_label: gettext("Archive it")
    ]
  end

  defp question(:unpublish, name) do
    [
      title: gettext("Take {$name} off the site?", name: name),
      body:
        gettext(
          "It becomes a draft. Buyers no longer find it; orders that have it stay as they are."
        ),
      tone: :warn,
      confirm_label: gettext("Set as draft")
    ]
  end

  defp question(:duplicate, name) do
    [
      title: gettext("Make a copy of {$name}?", name: name),
      body:
        gettext(
          "The copy is a draft with the same texts, photos, options and prices. Its SKUs end in -COPY and its stock starts at 0."
        ),
      tone: :info,
      confirm_label: gettext("Make the copy")
    ]
  end

  @doc "Changes the products `ids` and says what was done, with an Undo."
  @spec run(Socket.t(), move() | :export, [String.t()] | :too_many) :: Socket.t()
  def run(socket, _move, :too_many) do
    Toast.push(
      socket,
      :warn,
      gettext(
        ".input {$most :number}\n.match $most\none {{That is more than {$most} product. Pick up to {$most} at once: narrow the list with a filter, or tick them.}}\n* {{That is more than {$most} products. Pick up to {$most} at once: narrow the list with a filter, or tick them.}}",
        most: @most
      )
    )
  end

  def run(%{assigns: %{current_user: user}} = socket, move, ids) do
    before = read(ids, user)
    outcome = change(Map.values(before), move, user)
    changed = read(outcome.done, user)

    undo =
      for {id, now} <- changed,
          do: %{id: id, from: before[id].status, to: now.status, version: now.version}

    socket
    |> missing(before)
    |> done(move, changed, undo)
    |> refused(move, outcome.refused)
  end

  defp change(products, move, user) do
    products
    |> Enum.group_by(& &1.site_id, & &1.id)
    |> Enum.map(fn {site_id, ids} ->
      Catalogue.each_product(ids, move, tenant: site_id, actor: user)
    end)
    |> Enum.reduce(%{done: [], refused: []}, fn one, all ->
      %{done: one.done ++ all.done, refused: one.refused ++ all.refused}
    end)
  end

  defp missing(socket, before) when before == %{}, do: gone(socket)
  defp missing(socket, _found), do: socket

  defp gone(socket),
    do: Toast.push(socket, :warn, gettext("That product is not here any more."))

  defp done(socket, _move, changed, _undo) when changed == %{}, do: socket

  defp done(socket, move, changed, undo) do
    words =
      case Map.values(changed) do
        [product] -> said(move, name(product))
        many -> said_of_many(move, length(many))
      end

    Toast.push(socket, :ok, words, undo: {:product_moves, undo})
  end

  defp said(:publish, name), do: gettext("{$name} is live. Buyers can see it.", name: name)

  defp said(:unpublish, name),
    do:
      gettext("{$name} is a draft now. Buyers no longer see it; you go on working on it here.",
        name: name
      )

  defp said(:hide, name), do: gettext("{$name} is hidden from the site.", name: name)

  defp said(:archive, name),
    do: gettext("{$name} is archived. Off the site and out of the lists.", name: name)

  defp said(:restore, name), do: gettext("{$name} is a draft again.", name: name)

  defp said_of_many(:publish, count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} product is live now. Buyers can see it.}}\n* {{{$count} products are live now. Buyers can see them.}}",
        count: count
      )

  defp said_of_many(:unpublish, count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} product is a draft now. Buyers no longer see it; you go on working on it here.}}\n* {{{$count} products are drafts now. Buyers no longer see them; you go on working on them here.}}",
        count: count
      )

  defp said_of_many(:hide, count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} product is hidden from the site.}}\n* {{{$count} products are hidden from the site.}}",
        count: count
      )

  defp said_of_many(:archive, count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} product is archived. Off the site and out of the lists.}}\n* {{{$count} products are archived. Off the site and out of the lists.}}",
        count: count
      )

  defp said_of_many(:restore, count),
    do:
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} product is a draft again.}}\n* {{{$count} products are drafts again.}}",
        count: count
      )

  defp refused(socket, _move, []), do: socket

  defp refused(socket, move, refused) do
    {named, more} = Enum.split(refused, 3)

    names =
      named
      |> Enum.map(&"#{&1.name || gettext("No name yet")} (#{why(move, &1.error)})")
      |> Bidi.named(length(more))

    Toast.push(socket, :warn, left(move, names), ms: 12_000)
  end

  defp left(:publish, names), do: gettext("Not live yet: {$names}.", names: names)
  defp left(_move, names), do: gettext("Left as it was: {$names}.", names: names)

  @doc "Why a product was refused, in a few words: what it lacks to go live, or the sentence of who refused."
  @spec why(move() | nil, term()) :: String.t()
  def why(:publish, %{errors: errors} = error) do
    case errors |> Enum.map(&lacks/1) |> Enum.reject(&is_nil/1) |> Enum.uniq() do
      [] -> Refusal.sentence(error)
      lacks -> Localized.list(lacks, list_style: :unit)
    end
  end

  def why(_move, error), do: Refusal.sentence(error)

  defp lacks(%{field: :name}), do: gettext("no name in the main language")
  defp lacks(%{field: :photos}), do: gettext("no photo")
  defp lacks(%{field: :variants}), do: gettext("nothing on sale")
  defp lacks(%{field: :price_minor}), do: gettext("no price")
  defp lacks(_another), do: nil

  @doc "Makes a draft copy of the product and says so, with a link to it."
  @spec duplicate(Socket.t(), String.t()) :: Socket.t()
  def duplicate(%{assigns: %{current_user: user}} = socket, id) do
    with [%{site_id: site_id}] <- Map.values(read([id], user)),
         {:ok, copy} <- MishkaCommerce.duplicate_product(id, tenant: site_id, actor: user) do
      name = name(read([copy.id], user)[copy.id])

      Toast.push(
        socket,
        :ok,
        gettext("A draft copy is made: {$name}. Its stock starts at 0.", name: name),
        navigate: "/admin/dashboard/commerce/products/#{copy.id}",
        link_label: gettext("Open the copy")
      )
    else
      [] -> gone(socket)
      {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
    end
  end

  @doc "Answers the Undo of a toast of `run/3`."
  @spec undo(Socket.t(), [map()]) :: Socket.t()
  def undo(%{assigns: %{current_user: user}} = socket, moves) do
    now = moves |> Enum.map(& &1.id) |> read(user)

    {same, moved} =
      Enum.split_with(moves, fn %{id: id, to: to, version: version} ->
        match?(%{status: ^to, version: ^version}, now[id])
      end)

    refused =
      same
      |> Enum.group_by(&steps/1, &now[&1.id])
      |> Enum.flat_map(fn {steps, products} -> back(steps, products, user) end)

    socket
    |> taken_back(length(same) - length(refused))
    |> since(length(moved))
    |> refused(:undo, refused)
  end

  defp back(steps, products, user) do
    {_left, refused} =
      Enum.reduce(steps, {products, []}, fn step, {products, refused} ->
        outcome = change(products, step, user)
        {Enum.filter(products, &(&1.id in outcome.done)), refused ++ outcome.refused}
      end)

    refused
  end

  defp steps(%{from: :draft, to: :archived}), do: [:restore]
  defp steps(%{from: from, to: :archived}), do: [:restore, to(from)]
  defp steps(%{from: from}), do: [to(from)]

  defp to(:live), do: :publish
  defp to(:hidden), do: :hide
  defp to(:draft), do: :unpublish
  defp to(:archived), do: :archive

  defp taken_back(socket, 0), do: socket
  defp taken_back(socket, _count), do: Toast.push(socket, :info, gettext("Taken back."))

  defp since(socket, 0), do: socket

  defp since(socket, count) do
    Toast.push(
      socket,
      :warn,
      gettext(
        ".input {$count :number}\n.match $count\none {{{$count} product was changed since, so it stays as it is.}}\n* {{{$count} products were changed since, so they stay as they are.}}",
        count: count
      )
    )
  end

  ## Reading

  @doc "The products of `undo/2`'s moves as they are now, for the table to put back in their place."
  @spec records([map()], map()) :: [map()]
  def records(moves, user), do: moves |> Enum.map(& &1.id) |> read(user) |> Map.values()

  defp read(ids, user) do
    Product
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.load(texts: [:language, :name, :tagline])
    |> Ash.Query.for_read(
      Reader.action(user.site_id, :read, :master_read),
      %{},
      Reader.opts(user)
    )
    |> Ash.read!()
    |> Map.new(&{&1.id, &1})
  end

  @doc "What a product with its texts is called."
  @spec name(map()) :: String.t()
  def name(%{texts: texts, site_id: site_id}),
    do: Names.of(texts, Languages.site(site_id)).name || gettext("No name yet")
end
