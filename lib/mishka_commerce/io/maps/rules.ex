# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Maps.Rules do
  @moduledoc """
  The rules of a store, one a row, to have the same in another store. One is found by its id, else by its name, which is one of a kind.
  Its conditions and its steps are each one cell, as an export wrote it. **A new rule is switched off** when the file says so, or on.
  """

  @behaviour MishkaCommerce.Io.Mapping

  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCommerce.Io.Cells, only: [json: 1, yes_no: 1]
  import MishkaCommerce.Io.Mapping, only: [column: 2, column: 3]

  require Ash.Query

  alias MishkaCommerce.Custom.Rule
  alias MishkaCommerce.Io.{Cells, Same, Wrong}

  @impl true
  def key, do: "rules"

  @impl true
  def label, do: gettext("Rules")

  @impl true
  def permissions, do: ["admin:dashboard:commerce:extend", "admin:api:commerce:extend"]

  @impl true
  def find_by, do: [{gettext("Name"), "name"}]

  @impl true
  def columns(_site_id) do
    [
      column("id", gettext("Id")),
      column("name", gettext("Name")),
      column("event", gettext("When")),
      column("conditions", gettext("Only if")),
      column("steps", gettext("Then")),
      column("on", gettext("On"), :yes_no)
    ]
  end

  @impl true
  def query(%{opts: opts}), do: Ash.Query.for_read(Rule, :read, %{}, opts)

  @impl true
  def rows(rules, _scope) do
    for rule <- rules do
      [
        %{
          "id" => rule.id,
          "name" => rule.name,
          "event" => rule.event,
          "conditions" => json(rule.conditions),
          "steps" => json(rule.steps),
          "on" => yes_no(rule.on)
        }
      ]
    end
  end

  @impl true
  def find([%{cells: cells}], %{run: %{find_by: by}} = scope),
    do: {:ok, Enum.find_value(Enum.uniq([by, "id", "name"]), &by(&1, cells, scope))}

  defp by("id", %{"id" => id}, scope),
    do: if(id = Cells.id(id), do: one(Ash.Query.filter(Rule, id == ^id), scope))

  defp by("name", %{"name" => name}, scope) do
    case name |> String.trim() |> String.downcase() do
      "" -> nil
      name -> one(Ash.Query.filter(Rule, string_downcase(name) == ^name), scope)
    end
  end

  defp by(_column, _cells, _scope), do: nil

  defp one(query, %{opts: opts}),
    do: query |> Ash.Query.for_read(:read, %{}, opts) |> Ash.Query.limit(1) |> Ash.read_one!()

  @impl true
  def write([%{line: line, cells: cells}] = rows, rule, %{opts: opts} = scope) do
    shown = if rule, do: [rule] |> rows(scope) |> hd() |> hd(), else: %{}
    said = cells |> Same.changed(shown, columns(nil)) |> Map.delete("id")

    if rule && said == %{} do
      {:ok, :same}
    else
      with {:ok, attrs} <- Cells.read(said, line, kinds()),
           {on, attrs} = Map.pop(attrs, :on),
           {:ok, rule} <- save(rule, attrs, rows, opts),
           {:ok, _rule} <- turned(rule, on, rows, opts),
           do: {:ok, :done}
    end
  end

  defp kinds do
    [
      {"name", :name, :text},
      {"event", :event, :text},
      {"conditions", :conditions, :json},
      {"steps", :steps, :json},
      {"on", :on, :yes_no}
    ]
  end

  defp save(nil, attrs, rows, opts),
    do:
      attrs
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> MishkaCommerce.add_rule(opts)
      |> done(rows)

  defp save(rule, attrs, _rows, _opts) when attrs == %{}, do: {:ok, rule}

  defp save(rule, attrs, rows, opts) do
    attrs =
      Map.new(attrs, fn {name, value} ->
        {name, if(name in [:conditions, :steps], do: value || [], else: value)}
      end)

    rule |> MishkaCommerce.update_rule(attrs, opts) |> done(rows)
  end

  defp turned(rule, nil, _rows, _opts), do: {:ok, rule}
  defp turned(%{on: same} = rule, same, _rows, _opts), do: {:ok, rule}
  defp turned(rule, on, rows, opts), do: rule |> MishkaCommerce.turn_rule(on, opts) |> done(rows)

  defp done({:ok, record}, _rows), do: {:ok, record}
  defp done({:error, error}, rows), do: Wrong.of(error, rows)
end
