# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Cells do
  @moduledoc """
  Reads the cells of a file the way a person fills them in: `yes`, `1,234.50`, `$28`, a list with a line between its parts. What cannot
  be read is said in a sentence.

      Cells.read(%{"price" => "28", "for_sale" => "yes"}, 4, [
        {"price", :price, {:money, "USD"}},
        {"for_sale", :active, :yes_no}
      ])
      #=> {:ok, %{price: Money.new(:USD, "28.00"), active: true}}

  A cell that is not in the row is not in the answer, and an empty one is nil there.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerce.Io.Mapping

  @marks {".", ","}
  @between " | "

  @typedoc "What a cell holds."
  @type kind ::
          :text
          | :whole
          | :yes_no
          | :date
          | :list
          | :json
          | {:money, String.t()}
          | {:one_of, [atom()]}
          | {:currency, String.t()}

  @doc "The attributes the cells of a row say, each `{column, attribute, kind}`, or every cell that says nothing readable."
  @spec read(map(), pos_integer(), [{String.t(), term(), kind()}]) ::
          {:ok, map()} | {:error, [Mapping.problem()]}
  def read(cells, line, wanted) do
    {attrs, wrong} =
      for {column, name, kind} <- wanted, is_map_key(cells, column), reduce: {%{}, []} do
        {attrs, wrong} ->
          case one(String.trim(cells[column]), kind) do
            {:ok, value} -> {Map.put(attrs, name, value), wrong}
            {:error, sentence} -> {attrs, [{line, column, sentence} | wrong]}
          end
      end

    if wrong == [], do: {:ok, attrs}, else: {:error, Enum.reverse(wrong)}
  end

  @doc "The value of one cell."
  @spec one(String.t(), kind()) :: {:ok, term()} | {:error, String.t()}
  def one("", :list), do: {:ok, []}
  def one("", _kind), do: {:ok, nil}
  def one(text, :text), do: {:ok, text}

  def one(text, :whole) do
    case TypedNumber.read(text, decimals: 0, marks: @marks) do
      {:ok, number} -> {:ok, Decimal.to_integer(number)}
      {:error, _why} -> {:error, gettext("“{$cell}” is not a whole number.", cell: short(text))}
    end
  end

  def one(text, :yes_no) do
    case String.downcase(text) do
      yes when yes in ~w(yes y true 1 on x) -> {:ok, true}
      no when no in ~w(no n false 0 off) -> {:ok, false}
      _another -> {:error, gettext("“{$cell}” is neither yes nor no.", cell: short(text))}
    end
  end

  def one(text, :date) do
    case Date.from_iso8601(text) do
      {:ok, day} ->
        {:ok, day}

      {:error, _no_day} ->
        {:error,
         gettext(
           "“{$cell}” is not a day. Write the year, the month and the day, such as 2026-12-02.",
           cell: short(text)
         )}
    end
  end

  def one(text, :list), do: {:ok, listed(text)}

  def one(text, :json) do
    case JSON.decode(text) do
      {:ok, value} when is_map(value) or is_list(value) ->
        {:ok, value}

      _broken ->
        {:error,
         gettext(
           "This cell is written by an export, and was changed so it cannot be read. Take it from the file again."
         )}
    end
  end

  def one(text, {:money, currency}) do
    case Amount.read(text, currency, marks: @marks) do
      {:ok, money} -> {:ok, money}
      {:error, why} -> {:error, no_money(why, short(text), currency)}
    end
  end

  def one(text, {:one_of, choices}) do
    wanted = text |> String.downcase() |> String.replace(" ", "_")

    case Enum.find(choices, &(to_string(&1) == wanted)) do
      nil ->
        {:error,
         gettext("“{$cell}” is not one of {$choices}.",
           cell: short(text),
           choices: Localized.list(Enum.map(choices, &to_string/1), list_style: :or)
         )}

      choice ->
        {:ok, choice}
    end
  end

  def one(text, {:currency, currency}) do
    if String.upcase(text) == currency,
      do: {:ok, currency},
      else:
        {:error,
         gettext(
           "The prices of this row are in {$theirs}, and this store sells in {$ours}. Change the prices first.",
           theirs: short(text),
           ours: currency
         )}
  end

  defp no_money(:negative, cell, _currency), do: gettext("“{$cell}” is below zero.", cell: cell)

  defp no_money(:too_many_decimals, cell, currency) do
    gettext("“{$cell}” has more decimals than {$currency} has.", cell: cell, currency: currency)
  end

  defp no_money(:too_large, cell, _currency),
    do: gettext("“{$cell}” is larger than an amount can be.", cell: cell)

  defp no_money(_no_number, cell, _currency),
    do: gettext("“{$cell}” is not an amount. Write a number, such as 28.50.", cell: cell)

  defp short(text),
    do: if(String.length(text) > 40, do: String.slice(text, 0, 39) <> "…", else: text)

  @doc "The id a cell holds, `nil` when it is none."
  @spec id(String.t()) :: Ecto.UUID.t() | nil
  def id(text) do
    case text |> String.trim() |> Ecto.UUID.cast() do
      {:ok, id} -> id
      :error -> nil
    end
  end

  @doc "The parts of a cell with several things in it."
  @spec listed(String.t()) :: [String.t()]
  def listed(text) do
    text
    |> String.split(["|", "\n"])
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  @doc "Several things as one cell, nil for none."
  @spec joined([String.t() | nil]) :: String.t() | nil
  def joined([]), do: nil
  def joined(parts), do: Enum.map_join(parts, @between, &String.replace(&1 || "", "|", "/"))

  @doc "A yes or a no as a cell."
  @spec yes_no(boolean() | nil) :: String.t() | nil
  def yes_no(true), do: "yes"
  def yes_no(false), do: "no"
  def yes_no(nil), do: nil

  @doc "An amount as a cell, nil for one that is not there or that the reader may not see."
  @spec money(term()) :: String.t() | nil
  def money(%Money{} = money), do: Amount.plain(money)
  def money(_none_or_hidden), do: nil

  @doc "A map or a list as a cell, nil for an empty one."
  @spec json(term()) :: String.t() | nil
  def json(nothing) when nothing in [nil, [], %{}], do: nil
  def json(value) when is_map(value) or is_list(value), do: Jason.encode!(value)
  def json(_hidden), do: nil

  @doc "A plain value as a cell, nil for one the reader may not see."
  @spec plain(term()) :: String.t() | integer() | nil
  def plain(%Ash.ForbiddenField{}), do: nil
  def plain(%Ash.CiString{} = text), do: to_string(text)
  def plain(%Date{} = day), do: Date.to_iso8601(day)
  def plain(%DateTime{} = at), do: at |> DateTime.truncate(:second) |> DateTime.to_iso8601()
  def plain(%_struct{}), do: nil
  def plain(nil), do: nil
  def plain(value) when is_boolean(value), do: yes_no(value)
  def plain(value) when is_atom(value), do: Atom.to_string(value)
  def plain(value) when is_binary(value) or is_integer(value), do: value
  def plain(_another), do: nil
end
