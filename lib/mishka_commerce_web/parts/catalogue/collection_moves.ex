# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionMoves do
  @moduledoc """
  What a press does to a collection on Collections and on its own page, with the words for the toast and what takes it back:

      {tone, words, opts} = CollectionMoves.drop_rule(id, rule, user)
      Toast.push(socket, tone, words, opts)

  The collection is read again before each, as the person who pressed, so a press on a page that is behind acts on what is
  there, and one of another store is "gone".
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.{Collection, Collections, Product}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, ProductRow}
  alias MishkaCommerceWeb.Shared.Refusal

  @load [:listed, :drafts_count, :archived_count]
  @switches [:in_menu, :on_home, :hidden]
  @words [:name, :note, :texts]
  @undo_ms 20_000

  @type told :: {:ok | :info | :warn | :error, String.t(), keyword()}

  @doc "The collection as it is now, for who may see it, or nil when it is deleted or was never theirs."
  @spec find(String.t(), map()) :: struct() | nil
  def find(id, user) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, collection} <- read(id, user) do
      collection
    else
      _gone -> nil
    end
  end

  defp read(id, %{site_id: nil} = master),
    do: MishkaCommerce.master_get_collection(id, actor: master, load: @load)

  defp read(id, %{site_id: site_id} = user),
    do: MishkaCommerce.get_collection(id, actor: user, tenant: site_id, load: @load)

  @doc "What a new collection is told with."
  @spec created(map()) :: String.t()
  def created(%{kind: :rule, name: name}),
    do: gettext("{$name} is created. It filled itself.", name: name)

  def created(%{name: name}), do: gettext("{$name} is created.", name: name)

  ## What is pressed

  @doc "Moves it to the place `to` of the menu."
  @spec in_menu(String.t(), integer(), map()) :: told()
  def in_menu(id, to, user) do
    run(id, user, fn collection, opts ->
      with {:ok, _moved} <- MishkaCommerce.move_collection_in_menu(collection, max(to, 0), opts),
           do: {:ok, gettext("The menu shows the new order."), []}
    end)
  end

  @doc """
  Sets one of its three switches, `:in_menu`, `:on_home` or `:hidden`, to what the person saw it would be. The Undo puts all
  three back, as being in the menu or on the home page shows a hidden one.
  """
  @spec turn(String.t(), :in_menu | :on_home | :hidden, boolean(), map()) :: told()
  def turn(id, switch, on?, user) do
    run(id, user, fn collection, opts ->
      with {:ok, shown} <- MishkaCommerce.show_collection(collection, %{switch => on?}, opts) do
        {:ok, turned(switch, on?, collection.name),
         undo(:show, id, Map.take(collection, @switches), Map.take(shown, @switches))}
      end
    end)
  end

  defp turned(:in_menu, true, name), do: gettext("{$name} is in the menu now.", name: name)
  defp turned(:in_menu, false, name), do: gettext("{$name} left the menu.", name: name)
  defp turned(:on_home, true, _name), do: gettext("The home page shows it now.")
  defp turned(:on_home, false, _name), do: gettext("It left the home page.")
  defp turned(:hidden, true, name), do: gettext("{$name} is hidden from the site.", name: name)
  defp turned(:hidden, false, name), do: gettext("{$name} is on the site again.", name: name)

  @doc "Puts its products in another order, or has it need every rule or one of them."
  @spec arrange(String.t(), map(), map()) :: told()
  def arrange(id, facts, user) do
    run(id, user, fn collection, opts ->
      before = Map.take(collection, Map.keys(facts))

      with {:ok, _arranged} <- MishkaCommerce.arrange_collection(collection, facts, opts),
           do: {:ok, arranged(facts), undo(:arrange, id, before, facts)}
    end)
  end

  defp arranged(%{sort: _sort}), do: gettext("The site shows the new order.")

  defp arranged(%{match: :any}),
    do: gettext("One rule is enough now. The list filled itself again.")

  defp arranged(%{match: :all}),
    do: gettext("Every rule counts now. The list filled itself again.")

  @doc "Moves a product to the place `to`."
  @spec place(String.t(), String.t(), integer(), map()) :: told()
  def place(id, product_id, to, user) do
    run(id, user, fn collection, opts ->
      with {:ok, _moved} <-
             MishkaCommerce.place_in_collection(collection, product_id, max(to, 0), opts),
           do: {:ok, gettext("The site shows the new order."), []}
    end)
  end

  @doc "Takes a product out."
  @spec take_out(String.t(), String.t(), map()) :: told()
  def take_out(id, product_id, user) do
    run(id, user, fn collection, opts ->
      at = Collections.place_of(collection, product_id)

      with {:ok, _less} <- MishkaCommerce.take_from_collection(collection, product_id, opts),
           do: {:ok, out(product(product_id, opts), collection), back_at(id, product_id, at)}
    end)
  end

  defp out(product, %{name: name}),
    do: gettext("{$product} is out of {$name}.", product: product, name: name)

  defp back_at(_id, _product_id, nil), do: []
  defp back_at(id, product_id, at), do: undoing({:collection_put_back, id, product_id, at})

  defp product(id, opts) do
    case Ash.get(Product, id, [load: [:listed]] ++ opts) do
      {:ok, product} -> ProductRow.name(product)
      {:error, _gone} -> gettext("A product")
    end
  end

  @doc "Takes `rule` away, wherever it stands by now."
  @spec drop_rule(String.t(), map(), map()) :: told()
  def drop_rule(id, rule, user) do
    run(id, user, fn %{rules: rules} = collection, opts ->
      with index when is_integer(index) <- Enum.find_index(rules, &(&1 == rule)),
           {:ok, _less} <- MishkaCommerce.drop_collection_rule(collection, rule, opts) do
        {:ok, gettext("The rule is removed. The list filled itself again."),
         undoing({:collection_rule_back, id, rule, index})}
      else
        nil -> {:ok, gettext("The rule was gone already."), []}
        refused -> refused
      end
    end)
  end

  @doc "Deletes it. Its products stay."
  @spec remove(String.t(), map()) :: told()
  def remove(id, user) do
    run(id, user, fn collection, opts ->
      with {:ok, _gone} <- MishkaCommerce.remove_collection(collection, opts) do
        {:ok, gettext("{$name} is deleted. Its products are still here.", name: collection.name),
         [navigate: CollectionCards.path(), link_label: gettext("Back to collections")] ++
           undoing({:collection_restore, id, collection.site_id})}
      end
    end)
  end

  ## What the forms over it told

  @doc "What the window of its names saved: the collection as it was, and as it is."
  @spec renamed(map(), map()) :: told()
  def renamed(%{id: id} = before, now) do
    {:ok, named(before.name, now.name),
     undo(:words, id, Map.take(before, @words), Map.take(now, @words))}
  end

  defp named(same, same), do: gettext("\"{$name}\" is saved.", name: same)

  defp named(old, new),
    do:
      gettext("{$old} is called \"{$new}\" now. Its address stays the same.", old: old, new: new)

  @doc "What was added through a form, and its Undo."
  @spec added(map()) :: told()
  def added(%{added: [], called: name}),
    do: {:info, gettext("{$name} had them already.", name: name), []}

  def added(%{added: added, called: name, collection_id: id} = form) do
    {:ok, added_words(form, length(added), name), undoing({out_again(form), id, added})}
  end

  defp out_again(%{rules: _rules}), do: :collection_rules_out
  defp out_again(%{product_ids: _ids}), do: :collection_take_out

  defp added_words(%{rules: _rules}, count, _name) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{The rule is added. The list filled itself again.}}
      *   {{{$count} rules are added. The list filled itself again.}}\
      """,
      count: count
    )
  end

  defp added_words(_products, count, name) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} product is added to {$name}.}}
      *   {{{$count} products are added to {$name}.}}\
      """,
      count: count,
      name: name
    )
  end

  ## Undo

  defp undo(_way, _id, same, same), do: []
  defp undo(way, id, from, to), do: undoing({:collection_facts, way, id, %{from: from, to: to}})

  # As long as Stock gives: a page that is slow to draw takes its share of it.
  defp undoing(what), do: [undo: what, ms: @undo_ms]

  @doc """
  Takes a press back. What was set is put back only while it still is what the press made it, so nobody's later change is
  lost.
  """
  @spec take_back(tuple(), map()) :: told()
  def take_back({:collection_facts, way, id, %{from: from, to: to}}, user) do
    run(id, user, fn collection, opts ->
      with true <- Map.take(collection, Map.keys(to)) == to,
           {:ok, _back} <- set(way, collection, from, opts) do
        same()
      else
        false -> {:warn, gettext("Somebody changed it since, so it stays as it is."), []}
        refused -> refused
      end
    end)
  end

  def take_back({:collection_put_back, id, product_id, at}, user),
    do: again(id, user, &MishkaCommerce.add_to_collection(&1, [product_id], %{at: at}, &2))

  def take_back({:collection_rule_back, id, rule, at}, user),
    do: again(id, user, &MishkaCommerce.add_collection_rule(&1, [rule], %{at: at}, &2))

  def take_back({:collection_take_out, id, product_ids}, user),
    do: again(id, user, &each(&1, product_ids, &2, :out))

  def take_back({:collection_rules_out, id, rules}, user),
    do: again(id, user, &each(&1, rules, &2, :drop))

  def take_back({:collection_restore, id, site_id}, user) do
    opts = Reader.acting(user, site_id)

    with {:ok, collection} <- Ash.get(Collection, id, opts),
         {:ok, _back} <- MishkaCommerce.restore_collection(collection, opts) do
      same()
    else
      {:error, error} -> refused(error)
    end
  end

  defp set(:show, collection, facts, opts),
    do: MishkaCommerce.show_collection(collection, facts, opts)

  defp set(:arrange, collection, facts, opts),
    do: MishkaCommerce.arrange_collection(collection, facts, opts)

  defp set(:words, collection, facts, opts),
    do: MishkaCommerce.update_collection(collection, facts, opts)

  defp again(id, user, change) do
    run(id, user, fn collection, opts ->
      with {:ok, _back} <- change.(collection, opts), do: same()
    end)
  end

  defp each(collection, things, opts, way) do
    Enum.reduce_while(things, {:ok, collection}, fn thing, {:ok, collection} ->
      case gone(way, collection, thing, opts) do
        {:ok, collection} -> {:cont, {:ok, collection}}
        refused -> {:halt, refused}
      end
    end)
  end

  defp gone(:out, collection, id, opts),
    do: MishkaCommerce.take_from_collection(collection, id, opts)

  defp gone(:drop, collection, rule, opts),
    do: MishkaCommerce.drop_collection_rule(collection, rule, opts)

  defp same, do: {:info, gettext("It is as it was before."), []}

  defp run(id, user, change) do
    case find(id, user) do
      nil ->
        {:error, gettext("This collection is gone."), []}

      %{site_id: site_id} = collection ->
        collection |> change.(Reader.acting(user, site_id)) |> said()
    end
  end

  defp said({:error, error}), do: refused(error)
  defp said(told), do: told

  defp refused(error), do: {:error, Refusal.sentence(error), []}
end
