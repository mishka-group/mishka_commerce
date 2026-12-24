# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content do
  @moduledoc """
  The parts of a product as its save takes them (`content` of `MishkaCommerce.Catalogue.Product`), and
  the rules that look at them together. Each list that is given is the whole list, in its order: a row it
  names is changed, one it does not is taken off, a new one is made. A key a row leaves out stays as it is.

  | List | A row | How one is known again | Limit |
  |---|---|---|---|
  | `texts` | `language`, `name`, `tagline`, `description`, `slug`, `seo_title`, `seo_description`, `state` | `language` | the site's languages |
  | `options` | `id`, `name`, `values`, `looks`, `texts` | `id`, else the name | 3 |
  | `variants` | `id`, `option_values`, `sku`, `price`, `compare_at`, `cost`, `barcode`, `weight_grams`, `low_from`, `active`, `kind_data`, `custom` | `id`, else `option_values` | 24 |
  | `photos` | `id`, `media_id`, `alt`, `variant_id`, or `variant`, the option values of one | `id`, else `media_id` | 8 |
  | `parts` | `part_variant_id`, `quantity` | `part_variant_id` | 12, of 1 to 99 units |
  | `related` | `related_product_id` | itself | 8 |

  ## Texts

  The main language, the first of the site, always has a name. A row with no `slug` key keeps its address;
  a new row, or one with a blank `slug`, gets it from the name, with a number when it is taken. A language
  of the site that is left out is not translated any more. One the site dropped is kept.

  ## Options and variants

  `options` alone makes every combination a variant, up to 24 and refused beyond it: a combination that
  is there keeps its variant, a new one starts with the first variant's price, cost and weight.
  `variants` beside them names the combinations that are sold. With no option there is one variant. A
  variant with no `sku` gets one (`MishkaCommerce.Catalogue.Sku`). A renamed option, given with its
  `id`, moves its variants with it.

  `texts` of an option says what it and its values are called in another language of the site:
  `%{language: "es", name: "Talla", values: %{"Large" => "Grande"}}`. The name and the values themselves are in
  the main language, and stay what a variant, an address and an order name them by.

  A variant can't be taken off while a set has it as a part, or while something holds it
  (`MishkaCommerce.Catalogue.Holds`).

  ## Sets

  A product with `parts` is a set: one variant, no options, and parts that are other products of the
  store, no sets themselves, not archived, their stock counted.

  A refusal says which row it is about: its `path` is `[:content, :variants, 2]`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute

  alias MishkaCommerce.Amount

  alias MishkaCommerce.Catalogue.{
    Bundle,
    OptionType,
    Photo,
    Product,
    ProductText,
    RelatedProduct,
    Variant
  }

  alias MishkaCommerce.Catalogue.Content.{Options, Parts, Photos, Related, Texts, Variants}

  defmodule Type do
    @moduledoc "The shape of `content`: the lists of `MishkaCommerce.Catalogue.Content`, cast."

    use Ash.Type.NewType,
      subtype_of: :map,
      constraints: [
        fields: [
          texts: [
            type: {:array, :map},
            constraints: [
              items: [
                fields: [
                  language: [type: :string, allow_nil?: false],
                  name: [type: :string],
                  tagline: [type: :string],
                  description: [type: :string, constraints: [trim?: false]],
                  slug: [type: :string],
                  seo_title: [type: :string],
                  seo_description: [type: :string],
                  state: [type: :atom, constraints: [one_of: [:live, :draft]]]
                ]
              ]
            ]
          ],
          options: [
            type: {:array, :map},
            constraints: [
              items: [
                fields: [
                  id: [type: :uuid],
                  name: [type: :string, allow_nil?: false, constraints: [allow_empty?: true]],
                  values: [type: {:array, :string}, allow_nil?: false],
                  looks: [type: :map],
                  texts: [
                    type: {:array, :map},
                    constraints: [
                      items: [
                        fields: [
                          language: [type: :string, allow_nil?: false],
                          name: [type: :string],
                          values: [type: :map]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          variants: [
            type: {:array, :map},
            constraints: [
              items: [
                fields: [
                  id: [type: :uuid],
                  option_values: [type: :map],
                  sku: [type: :string],
                  price: [type: Amount],
                  compare_at: [type: Amount],
                  cost: [type: Amount],
                  barcode: [type: :string],
                  weight_grams: [type: :integer],
                  low_from: [type: :integer],
                  active: [type: :boolean],
                  kind_data: [type: :map],
                  custom: [type: :map]
                ]
              ]
            ]
          ],
          photos: [
            type: {:array, :map},
            constraints: [
              items: [
                fields: [
                  id: [type: :uuid],
                  media_id: [type: :uuid],
                  alt: [type: :string],
                  variant_id: [type: :uuid],
                  variant: [type: :map]
                ]
              ]
            ]
          ],
          parts: [
            type: {:array, :map},
            constraints: [
              items: [
                fields: [
                  part_variant_id: [type: :uuid, allow_nil?: false],
                  quantity: [type: :integer, allow_nil?: false]
                ]
              ]
            ]
          ],
          related: [
            type: {:array, :map},
            constraints: [
              items: [fields: [related_product_id: [type: :uuid, allow_nil?: false]]]
            ]
          ]
        ]
      ]
  end

  @resources [
    texts: ProductText,
    options: OptionType,
    variants: Variant,
    photos: Photo,
    parts: Bundle,
    related: RelatedProduct
  ]

  @typedoc """
  What a save works on: the product's `id`, `site_id` and `kind`, the lists `given`, the rows there are
  (`current`) and what each list becomes (`next`, filled in the order above).
  """
  @type state :: %{
          id: String.t(),
          site_id: String.t(),
          kind: String.t(),
          kind_changed?: boolean(),
          published?: boolean(),
          holders: list(),
          given: map(),
          current: map(),
          next: map()
        }

  @typedoc "One row to write: the one it changes, or nil for a new one, and its attributes."
  @type row :: {struct() | nil, map()}

  @typedoc "A refusal: where in the list, the field, and the sentence with its variables."
  @type refusal :: {non_neg_integer() | nil, atom(), String.t(), keyword()}

  @doc "The most of each list a product has."
  @spec limits() :: %{atom() => pos_integer()}
  def limits, do: %{options: 3, variants: 24, photos: 8, parts: 12, related: 8}

  @doc """
  Works out what the lists `given` make of a product, and refuses what breaks a rule, all of a
  list's refusals at once. It reads and writes nothing.
  """
  @spec plan(map()) :: {:ok, state()} | {:error, [Exception.t()]}
  def plan(%{id: _id, site_id: _site_id, given: given} = facts) do
    state = facts |> Map.put(:current, current(facts)) |> Map.put(:next, %{})

    [
      texts: Texts,
      options: Options,
      variants: Variants,
      photos: Photos,
      parts: Parts,
      related: Related
    ]
    |> Enum.reduce_while({:ok, state}, fn {list, module}, {:ok, state} ->
      with :ok <- within(list, given[list]),
           {:ok, rows} <- module.rows(given[list], state) do
        {:cont, {:ok, put_in(state.next[list], rows)}}
      else
        {:error, refusals} -> {:halt, {:error, Enum.map(refusals, &error(list, &1))}}
      end
    end)
  end

  defp within(_list, nil), do: :ok

  defp within(list, rows) do
    case limits()[list] do
      most when is_integer(most) and length(rows) > most ->
        {:error, [{nil, list, dgettext_noop("errors", "can be %{most} at most"), [most: most]}]}

      _within_or_none ->
        :ok
    end
  end

  defp error(list, {index, field, message, vars}) do
    path = [:content, list] ++ List.wrap(index)
    InvalidAttribute.exception(field: field, message: message, vars: vars, path: path)
  end

  defp current(%{new?: true}), do: Map.new(@resources, fn {list, _resource} -> {list, []} end)

  # Only the system reads here what the save itself was let to change.
  defp current(%{id: id, site_id: site_id}) do
    Map.new(@resources, fn {list, resource} ->
      rows =
        resource
        |> Ash.Query.filter(product_id == ^id)
        |> Ash.read!(tenant: site_id, authorize?: false)

      {list, Enum.sort_by(rows, &Map.get(&1, :position))}
    end)
  end

  @doc """
  Writes a plan, each row through its resource's own action, as the actor of `opts`: first what goes,
  then what changes, then what is new. Answers the ids of the variants whose price is another now.
  """
  @spec write(state(), keyword()) :: {:ok, [String.t()]} | {:error, Exception.t()}
  def write(%{next: next} = state, opts) do
    lists = for {list, resource} <- @resources, is_list(next[list]), do: {list, resource}

    with :ok <- each(Enum.reverse(lists), &remove(&1, state, opts)),
         :ok <- each(lists, &keep(&1, state, opts)) do
      {:ok, repriced(state)}
    end
  end

  defp each(items, fun) do
    Enum.reduce_while(items, :ok, fn item, :ok ->
      case fun.(item) do
        :ok -> {:cont, :ok}
        {:error, _error} = refused -> {:halt, refused}
      end
    end)
  end

  defp remove({list, _resource}, state, opts) do
    state
    |> removed(list)
    |> each(&(&1 |> Ash.destroy(from(list, opts)) |> placed(list, nil)))
  end

  @doc "The rows of `list` the plan takes off."
  @spec removed(state(), atom()) :: [struct()]
  def removed(%{current: current, next: next}, list) do
    kept = for {%{id: id}, _attrs} <- next[list] || [], do: id
    if next[list], do: Enum.reject(current[list], &(&1.id in kept)), else: []
  end

  defp keep({list, resource}, %{id: product_id, next: next}, opts) do
    next[list]
    |> Enum.with_index()
    |> Enum.sort_by(fn {{row, _attrs}, _index} -> is_nil(row) end)
    |> each(fn {written, index} ->
      written |> put(resource, product_id, from(list, opts)) |> placed(list, index)
    end)
  end

  # Only its product writes a part (`MishkaCommerce.Catalogue.Checks.FromProduct`).
  defp from(list, opts),
    do: Keyword.put(opts, :context, %{accessing_from: %{source: Product, name: list}})

  defp put({nil, attrs}, resource, product_id, opts) do
    {id, attrs} = Map.pop(attrs, :id)

    resource
    |> Ash.Changeset.for_create(:create, Map.put(attrs, :product_id, product_id), opts)
    |> made(id)
    |> Ash.create()
  end

  defp put({row, attrs}, _resource, _product_id, opts) do
    if Enum.any?(attrs, fn {key, value} -> another?(Map.fetch!(row, key), value) end),
      do: row |> Ash.Changeset.for_update(:update, attrs, opts) |> Ash.update(),
      else: :ok
  end

  defp another?(%Money{} = before, now), do: not Amount.same?(before, now)
  defp another?(before, now), do: before != now

  defp made(changeset, nil), do: changeset
  defp made(changeset, id), do: Ash.Changeset.force_change_attribute(changeset, :id, id)

  defp placed({:error, %{errors: [_ | _] = errors} = error}, list, index),
    do: {:error, %{error | errors: Enum.map(errors, &Ash.Error.set_path(&1, path(list, index)))}}

  defp placed({:error, error}, _list, _index), do: {:error, error}
  defp placed(_done, _list, _index), do: :ok

  defp path(list, nil), do: [:content, list]
  defp path(list, index), do: [:content, list, index]

  defp repriced(%{next: %{variants: rows}}) when is_list(rows) do
    for {%{id: id, price: before}, %{price: price}} <- rows,
        not Amount.same?(price, before),
        do: id
  end

  defp repriced(_state), do: []
end
