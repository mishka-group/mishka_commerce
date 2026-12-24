# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FixedFiltersTest do
  @moduledoc """
  A page fixes the filters of a table by name (`fixed_filters`), and gervaz leaves a name the table has no filter of out without a word,
  so the table shows the rows of everything. Each name a page gives is held against the filters of its table here.
  """

  use ExUnit.Case, async: true

  alias MishkaCommerce.Orders.Order
  alias MishkaGervaz.Resource.Info.Table

  @web "lib/mishka_commerce_web/"
  @worked_out %{"parts/orders/orders_of.ex" => {Order, [:customer, :bought]}}

  @doc false
  def fixed(source) do
    for tag <- source |> String.split("<.live_component") |> Enum.drop(1),
        [_all, resource] <- [Regex.run(~r/resource=\{([\w.]+)\}/, tag)],
        [_all, filters] <- [Regex.run(~r/^\s*fixed_filters=\{(.*)\}\s*$/m, tag)],
        do: {resource, names(Code.string_to_quoted!(filters))}
  end

  defp names({:%{}, _meta, pairs}), do: Keyword.keys(pairs)
  defp names(_worked_out), do: :worked_out

  defp resource(name, path) do
    code = path |> String.replace_suffix(".html.heex", ".ex") |> File.read!()

    {_code, found} =
      code
      |> Code.string_to_quoted!()
      |> Macro.prewalk([], fn
        {:alias, _meta, [{{:., _, [{:__aliases__, _, base}, :{}]}, _, many}]} = code, found ->
          {code, for({:__aliases__, _, last} <- many, do: base ++ last) ++ found}

        {:alias, _meta, [{:__aliases__, _, whole} | _as]} = code, found ->
          {code, [whole | found]}

        code, found ->
          {code, found}
      end)

    whole = Enum.find(found, &(to_string(List.last(&1)) == name))
    assert whole, "#{path} names #{name} without an alias"
    Module.concat(whole)
  end

  defp unknown(resource, names),
    do: names -- Enum.map(Table.filters(resource), & &1.name)

  test "each filter a page fixes is one of its table" do
    given =
      for path <- Path.wildcard(@web <> "**/*.{ex,heex}"),
          {name, names} <- fixed(File.read!(path)),
          do: {Path.relative_to(path, @web), resource(name, path), names}

    assert length(given) > 20

    wrong =
      for {path, resource, names} <- given,
          names != :worked_out,
          name <- unknown(resource, names),
          do: "#{path}: #{inspect(resource)} has no filter #{inspect(name)}"

    assert wrong == []
    assert Map.keys(@worked_out) == for({path, _resource, :worked_out} <- given, do: path)

    for {_path, {resource, names}} <- @worked_out, do: assert(unknown(resource, names) == [])
  end

  test "a page that names no filter of its table is found" do
    tag = "<.live_component\n  resource={Order}\n  fixed_filters={%{no_such: @id}}\n/>"
    assert [{"Order", [:no_such]}] = fixed(tag)
    assert unknown(Order, [:no_such]) == [:no_such]
  end
end
