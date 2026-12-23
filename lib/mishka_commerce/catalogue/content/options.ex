# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Options do
  @moduledoc "The `options` of a product's save. The rules are in `MishkaCommerce.Catalogue.Content`."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Content
  alias MishkaCommerce.Catalogue.Content.{OptionTexts, Swatches}

  @doc "What the options become, nil when none were given."
  @spec rows([map()] | nil, Content.state()) ::
          {:ok, [Content.row()] | nil} | {:error, [Content.refusal()]}
  def rows(nil, _state), do: {:ok, nil}

  def rows(given, %{current: %{options: held}, site_id: site_id}) do
    options =
      Enum.map(given, fn option ->
        %{option | name: tidy(option.name), values: Enum.map(option.values, &tidy/1)}
      end)

    refusals =
      options
      |> Enum.with_index()
      |> Enum.flat_map(fn {option, index} ->
        for {field, message} <- wrong(option, Enum.take(options, index)),
            do: {index, field, message, []}
      end)

    with [] <- refusals,
         {:ok, rows} <- options |> placed(held) |> Swatches.put(options, site_id) do
      OptionTexts.put(rows, options, site_id)
    else
      {:error, refusals} -> {:error, refusals}
      refusals -> {:error, refusals}
    end
  end

  defp placed(options, held), do: options |> Enum.with_index() |> Enum.map(&row(&1, held))

  @doc "A name or a value as it is kept: with no space around it and one between its words."
  @spec tidy(String.t() | nil) :: String.t()
  def tidy(text), do: (text || "") |> String.trim() |> String.replace(~r/\s+/u, " ")

  defp wrong(%{name: name, values: values}, before) do
    Enum.reject([name(name, Enum.map(before, & &1.name)), values(values)], &is_nil/1)
  end

  defp name("", _before), do: {:name, dgettext_noop("errors", "is needed")}

  defp name(name, before) do
    if key(name) in Enum.map(before, &key/1),
      do: {:name, dgettext_noop("errors", "is there twice")},
      else: nil
  end

  # A slash parts the values where a variant is written in one line: "Oat / 250 ml".
  defp values(values) do
    keys = Enum.map(values, &key/1)

    cond do
      values == [] or "" in values ->
        {:values, dgettext_noop("errors", "need at least one value")}

      Enum.any?(values, &String.contains?(&1, "/")) ->
        {:values, dgettext_noop("errors", "can't hold a slash")}

      Enum.uniq(keys) != keys ->
        {:values, dgettext_noop("errors", "hold one value twice")}

      true ->
        nil
    end
  end

  defp row({%{name: name, values: values} = option, position}, held) do
    row = Enum.find(held, &known?(&1, option))
    {row, %{name: name, values: values, position: position}}
  end

  defp known?(row, %{id: id}) when is_binary(id), do: row.id == id
  defp known?(row, %{name: name}), do: key(row.name) == key(name)

  @doc "How a name or a value is compared: whatever its case."
  @spec key(String.t()) :: String.t()
  def key(text), do: String.downcase(text)

  @doc "The options as they are once the plan is written: `[{name, values}]`, in their order."
  @spec final(Content.state()) :: [{String.t(), [String.t()]}]
  def final(%{next: %{options: nil}, current: %{options: held}}),
    do: Enum.map(held, &{&1.name, &1.values})

  def final(%{next: %{options: rows}}),
    do: Enum.map(rows, fn {_row, %{name: name, values: values}} -> {name, values} end)

  @doc "The new name of each option that is renamed."
  @spec renamed(Content.state()) :: %{String.t() => String.t()}
  def renamed(%{next: %{options: nil}}), do: %{}

  def renamed(%{next: %{options: rows}}) do
    for {%{name: before}, %{name: name}} <- rows, name != before, into: %{}, do: {before, name}
  end
end
