# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.CollectionForms do
  @moduledoc """
  What the forms of a collection ask and when (`MishkaCommerce.Catalogue.Fragments.CollectionForm`,
  `MishkaCommerce.Catalogue.AddForm`, `MishkaCommerce.Catalogue.RuleForm`), and how many products fit while the rules are
  filled in.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, CollectionFields, Collections}
  alias MishkaCommerce.Conditions
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.Parts.Catalogue.{CollectionCards, CollectionCount}
  alias MishkaCommerceWeb.Parts.Offers.Fields

  @doc "The two ways a collection is filled."
  @spec kinds() :: [map()]
  def kinds do
    [
      %{
        label: gettext("By hand"),
        value: :hand,
        icon: "edit",
        description: gettext("You pick the products and their order.")
      },
      %{
        label: gettext("By a rule"),
        value: :rule,
        icon: "bolt",
        description: gettext("Every product that fits is in it.")
      }
    ]
  end

  @spec by_hand?(map()) :: boolean()
  def by_hand?(state), do: Fields.value(state, :kind) != :rule

  @spec by_rule?(map()) :: boolean()
  def by_rule?(state), do: not by_hand?(state)

  @doc "The fields a rule can look at, of the store the form is for."
  @spec fields(map()) :: [map()]
  def fields(state), do: state |> FormStore.store() |> CollectionFields.all()

  @doc "The languages of the store beside its main one, `{name, code}`."
  @spec languages(map()) :: [{String.t(), String.t()}]
  def languages(state) do
    case store(state) do
      nil -> []
      site_id -> for code <- tl(Languages.site(site_id)), do: {Languages.name(code), code}
    end
  end

  @spec languages?(map()) :: boolean()
  def languages?(state), do: languages(state) != []

  defp store(%{form: %{data: %{site_id: site_id}}}) when is_binary(site_id), do: site_id
  defp store(state), do: FormStore.store(state)

  ## Products to pick

  @doc "The products a collection may take: of its store, not archived, and not in it already."
  @spec products(Ash.Query.t(), map()) :: Ash.Query.t()
  def products(query, state) do
    case FormStore.store(state) do
      nil ->
        Ash.Query.filter(query, false)

      site_id ->
        query
        |> Ash.Query.filter(site_id == ^site_id and status != :archived)
        |> without(state)
        |> Ash.Query.load([:listed])
        |> Ash.Query.sort(updated_at: :desc)
    end
  end

  defp without(query, %{defaults: %{collection_id: id}}) when is_binary(id),
    do: Ash.Query.filter(query, not exists(collection_items, collection_id == ^id))

  defp without(query, _none_yet), do: query

  @doc "How a product reads in the picker: a draft says so."
  @spec product(map()) :: String.t()
  def product(%{listed: %{name: name}, status: :live}), do: name || gettext("No name yet")

  def product(%{listed: %{name: name}, status: status}),
    do: "#{name || gettext("No name yet")} · #{Design.entry(:product, status).label}"

  @doc "The collections of the store that are kept by hand, `{name, id}`."
  @spec by_hand(map()) :: [{String.t(), String.t()}]
  def by_hand(state), do: state |> FormStore.store() |> Collections.names(:hand)

  @doc "Whether the page left the collection to pick, as Products does."
  @spec asks_which?(map()) :: boolean()
  def asks_which?(state), do: not match?(%{defaults: %{collection_id: _id}}, state)

  @doc "Whether the page left the products to pick, as One collection does."
  @spec asks_products?(map()) :: boolean()
  def asks_products?(state), do: not match?(%{defaults: %{product_ids: _ids}}, state)

  @doc "The form's `before_save`: what the page handed is taken, whatever was sent."
  @spec handed(map(), map()) :: map()
  def handed(%{"form" => values} = params, %{defaults: defaults}) do
    held =
      for {key, value} <- Map.take(defaults || %{}, [:collection_id, :product_ids]),
          into: %{},
          do: {to_string(key), value}

    %{params | "form" => Map.merge(values, held)}
  end

  def handed(params, _state), do: params

  ## What the rules come to

  @doc "Whether the form has rules that can be counted."
  @spec counted?(map()) :: boolean()
  def counted?(state), do: not is_nil(asked(state))

  @doc "How many live products fit the rules of the form right now, counted once they are drawn."
  @spec fits(map()) :: String.t() | Phoenix.LiveView.Rendered.t()
  def fits(state) do
    case asked(state) do
      nil -> ""
      collection -> CollectionCount.of(collection, :fits)
    end
  end

  @doc "What `Collections.fits/1` found, in a sentence."
  @spec said(map()) :: String.t()
  def said(%{all: {:exact, 0}}),
    do: gettext("No live product fits right now. The collection fills by itself when one does.")

  def said(%{all: {:at_least, _count} = more, live: live}) do
    gettext("{$count} of the {$live} live products fit right now.",
      count: CollectionCards.number(more),
      live: Localized.number(live)
    )
  end

  def said(%{all: {:exact, all}, live: live}) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} of the {$live} live products fits right now.}}
      *   {{{$count} of the {$live} live products fit right now.}}\
      """,
      count: all,
      live: Localized.number(live)
    )
  end

  defp asked(%{mode: :create} = state) do
    with site_id when is_binary(site_id) <- FormStore.store(state),
         true <- by_rule?(state),
         [_ | _] = rules <- Fields.value(state, :rules),
         nil <- Conditions.problem(rules, CollectionFields.all(site_id)) do
      %Collection{kind: :rule, match: :all, sort: :newest, rules: rules, site_id: site_id}
    else
      _not_filled_in -> nil
    end
  end

  defp asked(_state), do: nil
end
