# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Plain do
  @moduledoc """
  An email as plain text (`MishkaCommerce.Mail.Sheet`), for a program that shows no HTML and for a channel such as SMS. It says
  the same as the HTML, with each address written out, and has no invisible direction marks: they would be copied with a code
  or a number. Those of a sentence and those an Arabic amount is written with go alike.
  """

  @marks ~r/[\x{200E}\x{200F}\x{061C}\x{202A}-\x{202E}\x{2066}-\x{2069}]/u

  @doc "The whole text of the email."
  @spec render(struct()) :: String.t()
  def render(sheet) do
    [
      sheet.test,
      sheet.heading,
      sheet.greeting,
      sheet.text,
      Enum.map_join(sheet.lines, "\n", &line/1),
      Enum.map_join(sheet.rows, "\n", &row/1),
      sheet.code && row(sheet.code),
      sheet.button && sheet.button.label <> ":\n" <> sheet.button.href,
      foot(sheet)
    ]
    |> Enum.reject(&(&1 in [nil, ""]))
    |> Enum.join("\n\n")
    |> String.replace(@marks, "")
    |> Kernel.<>("\n")
  end

  defp line(%{note: note} = line) when note in [nil, ""],
    do: "#{line.quantity} x #{line.name}" <> amount(line)

  defp line(line), do: "#{line.quantity} x #{line.name} (#{line.note})" <> amount(line)

  defp amount(%{amount: nil}), do: ""
  defp amount(%{amount: amount}), do: "  " <> amount

  defp row(%{label: label, value: value}), do: "#{label}: #{value}"

  defp foot(%{store: store, stop: stop}) do
    address = [store.name, store.address] |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join(", ")

    [store.reply, address, stop && "#{stop.why} #{stop.label}:\n#{stop.href}"]
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
  end
end
