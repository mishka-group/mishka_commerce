# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Shapes do
  @moduledoc "A guarded_struct on its way into a JSON column, which its own `builder/1` reads back."

  alias MishkaCommerce.Amount

  @doc "A value as plain data: structs become maps, an amount what `Amount.kept/1` makes of it, and names become text, at every depth. The rest is kept."
  @spec to_data(term()) :: term()
  def to_data(%module{} = moment) when module in [Date, DateTime], do: module.to_iso8601(moment)
  def to_data(%Money{} = amount), do: Amount.kept(amount)
  def to_data(%_shape{} = struct), do: struct |> Map.from_struct() |> to_data()

  def to_data(%{} = map),
    do: Map.new(map, fn {name, value} -> {to_string(name), to_data(value)} end)

  def to_data(list) when is_list(list), do: Enum.map(list, &to_data/1)
  def to_data(value), do: value

  @doc "A kept map by the names of its fields, those with a value alone, for a caller that reads `map.city`."
  @spec to_atoms(map() | nil) :: map()
  def to_atoms(nil), do: %{}
  def to_atoms(%_shape{} = struct), do: struct |> Map.from_struct() |> to_atoms()

  def to_atoms(%{} = kept) do
    for {name, value} <- kept, value != nil, into: %{} do
      {if(is_binary(name), do: String.to_existing_atom(name), else: name), value}
    end
  end

  @doc "The value of `name` in a kept map, whether it was read from the table, by text, or was just written."
  @spec at(map() | nil, atom()) :: term()
  def at(nil, _name), do: nil
  def at(%{} = kept, name), do: Map.get(kept, name) || Map.get(kept, Atom.to_string(name))
end
