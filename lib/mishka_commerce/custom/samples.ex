# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Samples do
  @moduledoc """
  The custom fields, the record types and the rules of a sample store (`MishkaCommerce.Dev.Samples`), each made through its own action
  as the store's owner. A field is known again by its key, a type and a rule by their names.

  A field that is made now is filled in, in all the records but every fifth, with the `values` of its row one after the other. The
  rules come after the orders, so none of them runs on a sample order.
  """

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Custom.{Carriers, Field, RecordType, Rule}
  alias MishkaCommerce.Dev.{Sample, Samples}

  @records %{
    "product" => :product,
    "variant" => :variant,
    "order" => :order,
    "buyer" => :customer,
    "collection" => :collection
  }
  @kinds %{"bool" => "yes_no"}
  @filled 40
  @empty_each 5

  @doc "Makes what the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{} = sample) do
    [
      Samples.fill(sample, "fields", Field, {"field", :key}, &field(&1, sample)),
      Samples.fill(sample, "record_types", RecordType, {"name", :name}, &type(&1, sample)),
      Samples.fill(sample, "rules", Rule, {"name", :name}, &rule(&1, sample))
    ]
    |> Enum.reduce(&Map.merge(&1, &2, fn _count, one, other -> one + other end))
  end

  defp opts(%{site_id: site_id, actor: actor}), do: [tenant: site_id, actor: actor]

  defp field(row, sample) do
    record = Map.fetch!(@records, row["record"])

    %{key: key} =
      MishkaCommerce.add_field!(
        %{
          record: record,
          key: row["field"],
          name: row["name"],
          kind: Map.get(@kinds, row["kind"], row["kind"]),
          choices: row["choices"],
          places: row["shows"],
          translated: row["translated"]
        },
        opts(sample)
      )

    if row["values"], do: fill(record, key, row["values"], sample)
  end

  defp type(%{"records" => records} = row, sample) do
    type =
      MishkaCommerce.add_record_type!(
        %{name: row["name"], picked_on: row["picked_on"], fields: row["fields"]},
        opts(sample)
      )

    keys = Enum.map(type.fields, & &1["key"])

    ids =
      for %{"name" => name, "values" => values} <- records do
        facts = %{type_id: type.id, name: name, values: keys |> Enum.zip(values) |> Map.new()}
        MishkaCommerce.add_type_record!(facts, opts(sample)).id
      end

    fill(:product, type.key, ids, sample)
  end

  defp fill(record, key, values, sample) do
    record
    |> Carriers.resource()
    |> Ash.Query.for_read(:read, %{}, opts(sample))
    |> Ash.Query.limit(@filled)
    |> Ash.read!(page: false)
    |> Enum.with_index()
    |> Enum.reject(fn {_record, nth} -> rem(nth, @empty_each) == @empty_each - 1 end)
    |> Enum.each(fn {one, nth} ->
      value = Enum.at(values, rem(nth, length(values)))

      one
      |> Changeset.for_update(:save_fields, %{custom: %{key => value}}, opts(sample))
      |> Ash.update!()
    end)
  end

  defp rule(row, %{store: %{currency: currency}} = sample) do
    facts = %{
      name: row["name"],
      event: row["event"],
      conditions: Enum.map(row["conditions"], &priced(&1, currency)),
      steps: row["steps"]
    }

    rule = MishkaCommerce.add_rule!(facts, opts(sample))
    if not row["on"], do: MishkaCommerce.turn_rule!(rule, false, opts(sample))
  end

  defp priced(%{"field" => "total", "value" => amount} = condition, currency),
    do: %{condition | "value" => currency |> Amount.of(amount) |> Amount.kept()}

  defp priced(condition, _currency), do: condition
end
