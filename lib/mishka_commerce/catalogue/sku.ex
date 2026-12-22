# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Sku do
  @moduledoc """
  The SKU a variant gets when nobody gave it one: the store's prefix, three letters of the product's name
  and three of each option's value, `KC-MUG-OAT-250`. A word with no Latin letter or digit is `NEW` in the
  name and left out in a value. A number is added until no other variant of the store has it, whatever
  the case.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Catalogue.{Content, Variant}
  alias MishkaCommerce.Catalogue.Content.Options

  @numbers 2..40

  @doc """
  Gives each new row of a plan with no SKU one, and refuses one that is there twice or that another
  variant of the store has.
  """
  @spec fill([Content.row()], Content.state()) ::
          {:ok, [Content.row()]} | {:error, [Content.refusal()]}
  def fill(rows, state) do
    asked = Enum.map(rows, &asked(&1, state))
    taken = taken(asked, state)
    typed = for {:typed, sku} <- asked, do: key(sku)

    refusals =
      for {{:typed, sku}, index} <- Enum.with_index(asked),
          message = wrong(key(sku), typed, taken),
          do: {index, :sku, message, []}

    case refusals do
      [] -> {:ok, free(rows, asked, MapSet.union(taken, MapSet.new(typed)))}
      _some -> {:error, refusals}
    end
  end

  # One it has already may be written again, by itself.
  defp asked({row, attrs}, state) do
    case {blank(attrs[:sku]), row} do
      {nil, nil} -> {:made, make(state, attrs.option_values)}
      {nil, %{sku: sku}} -> {:typed, sku}
      {sku, _row} -> {:typed, sku}
    end
  end

  defp blank(nil), do: nil

  defp blank(sku) do
    case String.trim(sku) do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp wrong(key, typed, taken) do
    cond do
      Enum.count(typed, &(&1 == key)) > 1 ->
        dgettext_noop("errors", "is there twice")

      MapSet.member?(taken, key) ->
        dgettext_noop("errors", "another variant of this store has this SKU")

      true ->
        nil
    end
  end

  defp taken(asked, %{id: id, site_id: site_id}) do
    keys =
      Enum.flat_map(asked, fn
        {:typed, sku} -> [key(sku)]
        {:made, sku} -> sku |> numbered() |> Enum.map(&key/1)
      end)

    Variant |> Ash.Query.filter(product_id != ^id) |> held(keys, site_id)
  end

  defp held(query, keys, site_id) do
    query
    |> Ash.Query.filter(sku_key in ^keys)
    |> Ash.Query.select([:sku])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> MapSet.new(&key(&1.sku))
  end

  defp free(rows, asked, taken) do
    {done, _taken} =
      rows
      |> Enum.zip(asked)
      |> Enum.map_reduce(taken, fn
        {{row, attrs}, {:typed, sku}}, taken ->
          {{row, Map.put(attrs, :sku, sku)}, taken}

        {{row, attrs}, {:made, sku}}, taken ->
          {free, taken} = claim(sku, taken)
          {{row, Map.put(attrs, :sku, free)}, taken}
      end)

    done
  end

  defp claim(sku, taken) do
    free =
      Enum.find(numbered(sku), &(key(&1) not in taken)) ||
        "#{sku}-#{System.unique_integer([:positive])}"

    {free, MapSet.put(taken, key(free))}
  end

  @doc "A SKU for the copy of each variant, by the variant's id: its own with `-COPY`."
  @spec copies([Variant.t()], String.t()) :: %{String.t() => String.t()}
  def copies(variants, site_id) do
    wanted = Enum.map(variants, &{&1.id, String.slice(&1.sku, 0, 50) <> "-COPY"})
    keys = for {_id, sku} <- wanted, one <- numbered(sku), do: key(one)

    {copies, _taken} =
      Enum.map_reduce(wanted, held(Ash.Query.new(Variant), keys, site_id), fn {id, sku}, taken ->
        {free, taken} = claim(sku, taken)
        {{id, free}, taken}
      end)

    Map.new(copies)
  end

  defp numbered(sku), do: [sku | Enum.map(@numbers, &"#{sku}-#{&1}")]
  defp key(sku), do: String.downcase(sku)

  defp make(%{site_id: site_id} = state, values) do
    %{order_prefix: prefix} = MishkaCommerce.store_profile!(tenant: site_id, authorize?: false)
    named = for {name, _choices} <- Options.final(state), do: short(values[name])

    [prefix, short(name(state)) || "NEW" | named]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("-")
  end

  # The first name with Latin letters, the main language's before the others.
  defp name(%{next: %{texts: rows}, current: %{texts: held}}) do
    given = for {_row, %{name: name}} <- rows || [], do: name
    Enum.find(given ++ Enum.map(held, & &1.name), &short/1)
  end

  defp short(nil), do: nil

  defp short(text) do
    case text |> String.normalize(:nfd) |> String.replace(~r/[^A-Za-z0-9]/, "") do
      "" -> nil
      letters -> letters |> String.slice(0, 3) |> String.upcase()
    end
  end
end
