# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.JsonList do
  @moduledoc """
  The objects of a JSON list that comes in pieces, cut anywhere, each as its own text: `{1, ~s({"sku":"A"})}`. Only the object at hand
  is held. What is no list of objects, or an object of more than `longest` bytes, ends in `{number, {:stop, reason}}`.
  """

  @blank ~c" \t\r\n"

  @typedoc "Where the reader stands: before the list, between two objects, or in one."
  @type at :: :before | :between | {:in, non_neg_integer(), boolean() | :escaped} | :done | :over

  @doc "The objects of the list in `pieces`, with their number from 1."
  @spec objects(Enumerable.t(), pos_integer()) :: Enumerable.t()
  def objects(pieces, longest) do
    Stream.transform(
      pieces,
      fn -> {:before, "", 1} end,
      fn
        _piece, {:over, _held, _number} = state ->
          {:halt, state}

        piece, {at, held, number} ->
          {found, state} = scan(held <> piece, byte_size(held), at, number, [])
          bounded(found, state, longest)
      end,
      fn
        {at, _held, _number} = state when at in [:done, :over] -> {[], state}
        {_at, _held, number} = state -> {[{number, {:stop, :not_whole}}], state}
      end,
      fn _state -> :ok end
    )
  end

  defp bounded(found, {_at, held, number}, longest) when byte_size(held) > longest,
    do: {found ++ [{number, {:stop, :too_long}}], {:over, "", number}}

  defp bounded(found, state, _longest), do: {found, state}

  defp scan(text, from, at, number, found) do
    case text do
      <<_seen::binary-size(^from)>> ->
        {Enum.reverse(found), {at, kept(at, text), number}}

      <<_seen::binary-size(^from), byte, _rest::binary>> ->
        step(at, byte, text, from, number, found)
    end
  end

  defp step(at, byte, text, from, number, found)
       when at in [:before, :between, :done] and byte in @blank,
       do: scan(text, from + 1, at, number, found)

  defp step(:before, byte, text, from, number, found) when byte in [0xEF, 0xBB, 0xBF],
    do: scan(text, from + 1, :before, number, found)

  defp step(:before, ?[, text, from, number, found),
    do: scan(text, from + 1, :between, number, found)

  defp step(:between, ?,, text, from, number, found),
    do: scan(text, from + 1, :between, number, found)

  defp step(:between, ?], text, from, number, found),
    do: scan(text, from + 1, :done, number, found)

  defp step(:between, ?{, text, from, number, found) do
    <<_before::binary-size(^from), rest::binary>> = text
    scan(rest, 1, {:in, 1, false}, number, found)
  end

  defp step({:in, depth, :escaped}, _byte, text, from, number, found),
    do: scan(text, from + 1, {:in, depth, true}, number, found)

  defp step({:in, depth, true}, ?\\, text, from, number, found),
    do: scan(text, from + 1, {:in, depth, :escaped}, number, found)

  defp step({:in, depth, true}, byte, text, from, number, found),
    do: scan(text, from + 1, {:in, depth, byte != ?"}, number, found)

  defp step({:in, depth, false}, ?", text, from, number, found),
    do: scan(text, from + 1, {:in, depth, true}, number, found)

  defp step({:in, depth, false}, byte, text, from, number, found) when byte in [?{, ?[],
    do: scan(text, from + 1, {:in, depth + 1, false}, number, found)

  defp step({:in, 1, false}, byte, text, from, number, found) when byte in [?}, ?]] do
    size = from + 1
    <<object::binary-size(^size), rest::binary>> = text
    scan(rest, 0, :between, number + 1, [{number, :binary.copy(object)} | found])
  end

  defp step({:in, depth, false}, byte, text, from, number, found) when byte in [?}, ?]],
    do: scan(text, from + 1, {:in, depth - 1, false}, number, found)

  defp step({:in, _depth, _quoted} = at, _byte, text, from, number, found),
    do: scan(text, from + 1, at, number, found)

  defp step(_outside, _byte, _text, _from, number, found),
    do: {Enum.reverse([{number, {:stop, :no_list}} | found]), {:over, "", number}}

  defp kept({:in, _depth, _quoted}, text), do: text
  defp kept(_outside, _text), do: ""
end
