# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Variants do
  @moduledoc "The `variants` of a product's save. The rules are in `MishkaCommerce.Catalogue.Content`."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Bundle, Content, Holds, Kinds, Sku, Variant}
  alias MishkaCommerce.Catalogue.Content.Options
  alias MishkaCommerce.Custom.Fields

  @facts [
    :price,
    :compare_at,
    :cost,
    :barcode,
    :weight_grams,
    :low_from,
    :active,
    :kind_data,
    :custom
  ]
  @copied [:price, :compare_at, :cost, :weight_grams, :low_from]

  @doc "What the variants become, nil when neither they nor the options were given."
  @spec rows([map()] | nil, Content.state()) ::
          {:ok, [Content.row()] | nil} | {:error, [Content.refusal()]}
  def rows(
        nil,
        %{next: %{options: nil}, current: %{variants: [_ | _]}, kind_changed?: true} = state
      ),
      do: rows(Enum.map(state.current.variants, &%{id: &1.id}), state)

  def rows(nil, %{next: %{options: nil}, current: %{variants: [_ | _]}}), do: {:ok, nil}

  def rows(given, state) do
    options = Options.final(state)

    with {:ok, listed} <- listed(given, options, state),
         rows = Enum.map(listed, &row(&1, state)),
         :ok <- fitting(rows, options),
         {:ok, rows} <- with_kind(rows, state),
         {:ok, rows} <- with_fields(rows, state),
         {:ok, rows} <- Sku.fill(rows, state),
         :ok <- removable(rows, state) do
      placed = rows |> Enum.with_index() |> Enum.map(&placed/1)
      {:ok, placed}
    end
  end

  # The variants asked for, each with its value of every option.
  defp listed(given, options, state) when is_list(given) do
    held = moved(state)

    listed =
      Enum.map(given, fn variant ->
        row = Enum.find(held, &(&1.id == variant[:id]))
        values = variant[:option_values] || (row && row.option_values) || %{}
        Map.put(variant, :option_values, cased(values, options))
      end)

    case listed do
      [] -> {:error, [{nil, :variants, dgettext_noop("errors", "need at least one"), []}]}
      _some -> {:ok, listed}
    end
  end

  defp listed(nil, options, state) do
    count = Enum.reduce(options, 1, fn {_name, values}, count -> count * length(values) end)
    most = Content.limits().variants

    if count > most do
      message =
        dgettext_noop("errors", "make %{made} variants, and a product has %{most} at most")

      {:error, [{nil, :options, message, [made: count, most: most]}]}
    else
      {:ok, matrix(options, moved(state))}
    end
  end

  defp matrix(options, held) do
    start = held |> List.first(%{}) |> Map.take(@copied)

    options
    |> Enum.reduce([%{}], fn {name, values}, made ->
      for combination <- made, value <- values, do: Map.put(combination, name, value)
    end)
    |> Enum.map(fn combination ->
      case Enum.find(held, &(&1.option_values == combination)) do
        nil -> Map.put(start, :option_values, combination)
        variant -> %{id: variant.id, option_values: combination}
      end
    end)
  end

  # The variants there are, with the options already renamed.
  defp moved(%{current: %{variants: held}} = state) do
    renamed = Options.renamed(state)

    Enum.map(held, fn variant ->
      values =
        Map.new(variant.option_values, fn {name, value} ->
          {Map.get(renamed, name, name), value}
        end)

      %{variant | option_values: values}
    end)
  end

  # A value written in another case is the option's own.
  defp cased(values, options) do
    Map.new(values, fn {name, value} ->
      with {named, choices} <- find(options, name, &elem(&1, 0)),
           chosen when is_binary(chosen) <- find(choices, value, & &1) do
        {named, chosen}
      else
        _unknown -> {to_string(name), value}
      end
    end)
  end

  defp find(list, wanted, read) do
    key = wanted |> to_string() |> Options.key()
    Enum.find(list, &(&1 |> read.() |> Options.key() == key))
  end

  defp row(variant, %{current: %{variants: held}} = state) do
    values = variant.option_values
    named = moved(state)

    row =
      Enum.find(held, &(&1.id == variant[:id])) ||
        Enum.find(held, fn %{id: id} ->
          is_nil(variant[:id]) and
            Enum.any?(named, &(&1.id == id and &1.option_values == values))
        end)

    attrs = variant |> Map.take([:sku | @facts]) |> given() |> Map.put(:option_values, values)
    {row, with_id(attrs, row)}
  end

  # What a column can't leave empty is as good as not given.
  defp given(attrs) do
    Map.reject(attrs, fn {key, value} ->
      is_nil(value) and key in [:low_from, :active, :kind_data, :custom]
    end)
  end

  defp with_id(attrs, nil), do: Map.put(attrs, :id, Ash.UUIDv7.generate())
  defp with_id(attrs, _row), do: attrs

  defp fitting(rows, options) do
    all = Enum.map(rows, fn {_row, attrs} -> attrs.option_values end)

    refusals =
      for {values, index} <- Enum.with_index(all),
          message = wrong(values, options, Enum.take(all, index)),
          do: {index, :option_values, message, []}

    refused(refusals)
  end

  defp wrong(values, options, before) do
    cond do
      Enum.sort(Map.keys(values)) != options |> Enum.map(&elem(&1, 0)) |> Enum.sort() ->
        dgettext_noop("errors", "need a value of each option of the product")

      Enum.any?(options, fn {name, choices} -> values[name] not in choices end) ->
        dgettext_noop("errors", "hold a value its option does not have")

      values in before ->
        dgettext_noop("errors", "is there twice")

      true ->
        nil
    end
  end

  defp with_kind(rows, %{kind: kind, kind_changed?: changed?, site_id: site_id}) do
    {done, refusals} =
      rows
      |> Enum.with_index()
      |> Enum.map(fn {{row, attrs}, index} ->
        case kind_data(row, attrs, changed?) do
          :kept -> {{row, attrs}, nil}
          data -> kept(Kinds.cast(kind, :variant, data, site_id), {row, attrs}, index)
        end
      end)
      |> Enum.unzip()

    with :ok <- refusals |> Enum.reject(&is_nil/1) |> refused(), do: {:ok, done}
  end

  # A product that becomes another kind starts with nothing of the kind before.
  defp kind_data(_row, %{kind_data: data}, _changed?), do: data
  defp kind_data(nil, _attrs, _changed?), do: %{}
  defp kind_data(_row, _attrs, true), do: %{}
  defp kind_data(_row, _attrs, false), do: :kept

  defp kept({:ok, data}, {row, attrs}, _index), do: {{row, Map.put(attrs, :kind_data, data)}, nil}

  defp kept({:error, message}, written, index),
    do: {written, {index, :kind_data, message, []}}

  defp with_fields(rows, %{site_id: site_id}) do
    fields = Fields.of(:variant, site_id)

    {done, refusals} =
      rows
      |> Enum.with_index()
      |> Enum.map(fn {{row, attrs}, index} ->
        given = attrs[:custom]
        held = if row, do: row.custom, else: %{}

        if is_nil(given) and row do
          {{row, attrs}, []}
        else
          with_custom(Fields.cast(given || %{}, held, fields, site_id, true), {row, attrs}, index)
        end
      end)
      |> Enum.unzip()

    with :ok <- refusals |> List.flatten() |> refused(), do: {:ok, done}
  end

  defp with_custom({:ok, custom}, {row, attrs}, _index),
    do: {{row, Map.put(attrs, :custom, custom)}, []}

  defp with_custom({:error, wrong}, written, index),
    do: {written, Enum.map(wrong, fn {_key, sentence} -> {index, :custom, sentence, []} end)}

  defp removable(rows, %{current: %{variants: held}, site_id: site_id, holders: holders}) do
    kept = for {%{id: id}, _attrs} <- rows, do: id

    case Enum.reject(held, &(&1.id in kept)) do
      [] -> :ok
      gone -> let_go(gone, site_id, holders)
    end
  end

  defp let_go(variants, site_id, holders) do
    ids = Enum.map(variants, & &1.id)

    with :ok <- Holds.free(ids, site_id, holders),
         false <- in_a_set?(ids, site_id) do
      :ok
    else
      {:refuse, sentence} -> {:error, [{nil, :variants, sentence, []}]}
      true -> {:error, [{nil, :variants, in_a_set(), []}]}
    end
  end

  @doc "Whether a set has one of the variants as a part."
  @spec in_a_set?([String.t()], String.t()) :: boolean()
  def in_a_set?(ids, site_id) do
    Bundle
    |> Ash.Query.filter(part_variant_id in ^ids)
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc "What a person reads when one is."
  @spec in_a_set() :: String.t()
  def in_a_set, do: dgettext_noop("errors", "is a part of a set: take it out of the set first")

  defp placed({{row, attrs}, position}), do: {row, Map.put(attrs, :position, position)}

  @doc "The ids of the variants as they are once the plan is written."
  @spec final_ids(Content.state()) :: [String.t()]
  def final_ids(%{next: %{variants: nil}, current: %{variants: held}}),
    do: Enum.map(held, & &1.id)

  def final_ids(%{next: %{variants: rows}}), do: Enum.map(rows, &id/1)

  @doc "The id of the variant with these option values, nil when there is none."
  @spec id_of(map(), Content.state()) :: String.t() | nil
  def id_of(values, %{next: %{variants: nil}, current: %{variants: held}} = state) do
    wanted = cased(values, Options.final(state))
    Enum.find_value(held, &(&1.option_values == wanted && &1.id))
  end

  def id_of(values, %{next: %{variants: rows}} = state) do
    wanted = cased(values, Options.final(state))
    Enum.find_value(rows, fn {_row, attrs} = row -> attrs.option_values == wanted && id(row) end)
  end

  defp id({nil, %{id: id}}), do: id
  defp id({%Variant{id: id}, _attrs}), do: id

  defp refused([]), do: :ok
  defp refused(refusals), do: {:error, refusals}
end
