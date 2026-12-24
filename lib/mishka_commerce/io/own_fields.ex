# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.OwnFields do
  @moduledoc """
  The fields a store added itself (`MishkaCommerce.Custom.Field`) as columns, each named by its key, `custom.glaze`. A file is its
  address, a record its name, and a text that is said in several languages the words of each.

  They are read off the record as the person who asked, who is given none when they may not see them.
  """

  alias MishkaCommerce.Custom.{Fields, Kinds}
  alias MishkaCommerce.Io.{Mapping, Pictures}

  @doc "The columns of the fields of `record`. None for all stores."
  @spec columns(atom(), String.t() | nil) :: [Mapping.column()]
  def columns(_record, nil), do: []

  def columns(record, site_id) do
    for field <- Fields.of(record, site_id),
        do: Mapping.column(field.key, field.name, kind(field.kind))
  end

  defp kind(kind) when kind in ["number", "amount"], do: :number
  defp kind("yes_no"), do: :yes_no
  defp kind(_another), do: :text

  @doc "The cells of each of `records`, in their order."
  @spec cells([struct()], atom(), Mapping.scope()) :: [map()]
  def cells(records, record, %{site_id: site_id} = scope) do
    fields = of(record, scope)
    names = Fields.names(records, fields, site_id)

    for %{custom: custom} <- records, do: row(custom, fields, names, site_id)
  end

  defp row(%{} = custom, fields, names, site_id) when not is_struct(custom) do
    Map.new(fields, fn %{key: key, kind: kind} ->
      cell = custom[key] |> Kinds.written(names) |> written(kind, site_id)
      {key, cell}
    end)
  end

  defp row(_hidden, _fields, _names, _site_id), do: %{}

  defp written(true, _kind, _site_id), do: "yes"
  defp written("true", "yes_no", _site_id), do: "yes"
  defp written("false", "yes_no", _site_id), do: "no"
  defp written(path, "file", site_id), do: Pictures.address(path, site_id)
  defp written(text, _kind, _site_id), do: text

  defp of(record, %{site_id: site_id} = scope),
    do: Mapping.once(scope, {:fields, record}, fn -> Fields.of(record, site_id) end)

  @doc "What `cells` give the fields of `record`, for its `custom`. The fields check the rest themselves."
  @spec read(map(), pos_integer(), atom(), Mapping.scope()) ::
          {:ok, map()} | {:error, [Mapping.problem()]}
  def read(cells, line, record, scope) do
    {custom, wrong} =
      for %{key: key} = field <- of(record, scope), is_map_key(cells, key), reduce: {%{}, []} do
        {custom, wrong} ->
          case value(String.trim(cells[key]), field, scope) do
            {:ok, value} -> {Map.put(custom, key, value), wrong}
            :not_known -> {custom, wrong}
            {:error, sentence} -> {custom, [{line, key, sentence} | wrong]}
          end
      end

    if wrong == [], do: {:ok, custom}, else: {:error, Enum.reverse(wrong)}
  end

  @doc "The addresses of files `cells` has in the fields of `record`."
  @spec addresses(map(), atom(), Mapping.scope()) :: [String.t()]
  def addresses(cells, record, scope) do
    for %{key: key, kind: "file"} <- of(record, scope),
        %{^key => cell} <- [cells],
        address = String.trim(cell),
        address != "",
        do: address
  end

  defp value("", _field, _scope), do: {:ok, nil}

  defp value("{" <> _json = text, %{translated: true}, _scope) do
    case JSON.decode(text) do
      {:ok, %{} = words} -> {:ok, words}
      _plain_words -> {:ok, text}
    end
  end

  defp value(address, %{kind: "file"}, scope) do
    with {:ok, nil} <- Pictures.id(address, scope), do: :not_known
  end

  defp value(text, %{kind: "yes_no"}, _scope), do: {:ok, String.downcase(text)}
  defp value(text, _field, _scope), do: {:ok, text}
end
