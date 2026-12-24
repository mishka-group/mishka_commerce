# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Csv do
  @moduledoc """
  Rows as the text of a CSV file (RFC 4180), in UTF-8 with the mark a spreadsheet knows it by, and that text as rows again (`rows/2`).

  A cell a spreadsheet would run as a formula is written with an apostrophe before it, so a name such as `=HYPERLINK(...)` stays a
  text. `rows/2` takes that apostrophe away again. A text that has one there of its own gets a second, so every text comes back as it
  was. The marks that show a word in the
  other direction on a page (`MishkaCmsCore.Localized.unmark/1`) are characters in a file, so they are left out. An amount is given as
  `MishkaCommerce.Amount.plain/1`, with its currency in a column of its own.
  """

  alias MishkaCmsCore.Localized

  @mark "\uFEFF"
  @formula ~r/\A'*[=+\-@\t\r]/
  @made_harmless ~r/\A'+[=+\-@\t\r]/
  @between [",", ";", "\t"]

  @typedoc "The cells of a line, or why nothing can be read from it on: a letter that is not UTF-8, or a quote that never closes."
  @type line :: [String.t()] | {:stop, :encoding | :quote}

  @doc "What the file starts with, by which a spreadsheet knows its letters."
  @spec mark() :: String.t()
  def mark, do: @mark

  @doc "One line of the file, its cells as they are but for what a spreadsheet would run."
  @spec line([String.t() | integer() | nil]) :: iodata()
  def line(cells), do: [Enum.map_intersperse(cells, ",", &raw/1), "\r\n"]

  defp raw(nil), do: ""
  defp raw("" <> text), do: text |> harmless() |> quoted()
  defp raw(number), do: to_string(number)

  @doc "The file: `heads` on the first line, then a line for each row."
  @spec text([String.t()], Enumerable.t()) :: String.t()
  def text(heads, rows) do
    [heads]
    |> Stream.concat(rows)
    |> Enum.map(&[&1 |> Enum.map(fn cell -> cell(cell) end) |> Enum.intersperse(","), "\r\n"])
    |> then(&IO.iodata_to_binary([@mark, &1]))
  end

  defp cell(nil), do: ""

  defp cell(value) when is_binary(value),
    do: value |> Localized.unmark() |> harmless() |> quoted()

  defp cell(value), do: value |> to_string() |> quoted()

  defp harmless(text), do: if(text =~ @formula, do: "'" <> text, else: text)

  defp quoted(text) do
    if String.contains?(text, @between ++ ["\"", "\n", "\r"]),
      do: ["\"", String.replace(text, "\"", "\"\""), "\""],
      else: text
  end

  @doc """
  The lines of a file that comes in `pieces`, cut anywhere, each with its number from 1: `{1, ["sku", "price"]}`. Only the line at hand
  is held, and one of more than `longest` bytes is a quote that never closes. What stands between two cells is what the first line has.
  """
  @spec rows(Enumerable.t(), pos_integer()) :: Enumerable.t()
  def rows(pieces, longest) do
    Stream.transform(
      pieces,
      fn -> {:start, "", 1} end,
      fn
        _piece, {:over, _held, _number} = state -> {:halt, state}
        piece, {between, held, number} -> lines(between, held <> piece, number, longest, false)
      end,
      fn
        {between, held, number} when between != :over and held != "" ->
          lines(between, held, number, longest, true)

        state ->
          {[], state}
      end,
      fn _state -> :ok end
    )
  end

  defp lines(:start, text, number, longest, last?) do
    if last? or String.contains?(text, "\n") or byte_size(text) > longest do
      text = String.replace_prefix(text, @mark, "")

      case text do
        <<"sep=", between::binary-size(1), rest::binary>> when between in @between ->
          lines(between, String.trim_leading(rest), number, longest, last?)

        _names ->
          lines(between(text), text, number, longest, last?)
      end
    else
      {[], {:start, text, number}}
    end
  end

  defp lines(between, text, number, longest, last?) do
    ends = :binary.compile_pattern([between, "\n", "\r"])
    lines(text, {between, ends, longest, last?}, number, [])
  end

  defp lines("", {between, _ends, _longest, _last?}, number, found),
    do: {Enum.reverse(found), {between, "", number}}

  defp lines(text, {between, _ends, longest, last?} = how, number, found) do
    case cells(text, how, []) do
      {cells, rest} ->
        read = binary_part(text, 0, byte_size(text) - byte_size(rest))

        if String.valid?(read),
          do: lines(rest, how, number + 1, [{number, cells} | found]),
          else: over(found, number, :encoding)

      :more when last? or byte_size(text) > longest ->
        over(found, number, if(String.valid?(text), do: :quote, else: :encoding))

      :more ->
        {Enum.reverse(found), {between, text, number}}
    end
  end

  defp over(found, number, why),
    do: {Enum.reverse([{number, {:stop, why}} | found]), {:over, "", number}}

  defp cells(<<?", rest::binary>>, how, cells), do: in_quotes(rest, how, cells, [])
  defp cells(text, how, cells), do: plain(text, how, cells, [])

  defp plain(text, {_between, ends, _longest, last?} = how, cells, before) do
    case :binary.match(text, ends) do
      {at, 1} ->
        <<cell::binary-size(^at), rest::binary>> = text
        ended(rest, how, [read([before, cell]) | cells])

      :nomatch when last? ->
        {Enum.reverse([read([before, text]) | cells]), ""}

      :nomatch ->
        :more
    end
  end

  defp in_quotes(text, {_between, _ends, _longest, last?} = how, cells, before) do
    case :binary.split(text, "\"") do
      [_no_quote] -> :more
      [part, <<?", rest::binary>>] -> in_quotes(rest, how, cells, [before, part, ?"])
      [_part, ""] when not last? -> :more
      [part, rest] -> plain(rest, how, cells, [before, part])
    end
  end

  defp ended(<<"\r\n", rest::binary>>, _how, cells), do: {Enum.reverse(cells), rest}
  defp ended("\r", {_between, _ends, _longest, false}, _cells), do: :more

  defp ended(<<byte, rest::binary>>, _how, cells) when byte in [?\n, ?\r],
    do: {Enum.reverse(cells), rest}

  defp ended(<<_between, rest::binary>>, how, cells), do: cells(rest, how, cells)

  defp read(parts) do
    text = IO.iodata_to_binary(parts)
    if text =~ @made_harmless, do: binary_part(text, 1, byte_size(text) - 1), else: text
  end

  defp between(text) do
    names = text |> String.split(["\r", "\n"], parts: 2) |> hd()
    Enum.max_by(@between, &length(:binary.matches(names, &1)))
  end

  @doc "`text` as a part of a file's name: small letters, digits and dashes."
  @spec name(String.t()) :: String.t()
  def name(text) do
    text |> String.downcase() |> String.replace(~r/[^\p{L}\p{N}]+/u, "-") |> String.trim("-")
  end
end
