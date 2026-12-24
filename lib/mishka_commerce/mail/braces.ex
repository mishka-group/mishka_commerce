# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Braces do
  @moduledoc """
  The words in braces of an email's text: `Hi {name}`. A text is saved only when each of them is one the email knows
  (`check/2`), so no buyer reads a brace, and they are filled in once, so a value with braces in it stays as it is.
  """

  alias MishkaCommerce.Mail.Kind
  alias MishkaCommerce.Plugin.EmailWord
  alias MishkaCommerce.Plugins

  @own ["name", "store"]
  @word ~r/\{([a-z][a-z0-9_]*)\}/

  @doc "What may stand in braces in the email `kind` of the store: Commerce's own words, then those of the plugins."
  @spec known(Kind.t(), String.t()) :: [String.t()]
  def known(kind, site_id),
    do: @own ++ kind.words ++ Enum.map(brought(kind, site_id), & &1.info().word)

  @doc "The plugins that bring a word to the email. None takes the place of one of Commerce's own."
  @spec brought(Kind.t(), String.t()) :: [module()]
  def brought(%{key: key, words: words}, site_id) do
    EmailWord
    |> Plugins.all(site_id)
    |> Enum.filter(fn plugin ->
      %{word: word, emails: emails} = plugin.info()
      word not in ["days" | @own ++ words] and (emails == [] or key in emails)
    end)
    |> Enum.uniq_by(& &1.info().word)
  end

  @doc "`:ok`, or the first thing in braces that is none of `known`: a wrong word, or a brace left alone."
  @spec check(String.t(), [String.t()]) :: :ok | {:error, String.t()}
  def check(text, known) do
    case Enum.find(used(text), &(&1 not in known)) do
      nil -> text |> String.replace(@word, "") |> alone()
      wrong -> {:error, "{#{wrong}}"}
    end
  end

  defp alone(rest) do
    case Regex.run(~r/\{[^{}\s]{0,30}\}?|\}/, rest) do
      [brace] -> {:error, brace}
      nil -> :ok
    end
  end

  @doc "The words a text uses, each once."
  @spec used(String.t()) :: [String.t()]
  def used(text), do: @word |> Regex.scan(text) |> Enum.map(&List.last/1) |> Enum.uniq()

  @doc "`text` with its words filled from `values`. One nobody gave a value goes, with the blank before it."
  @spec fill(String.t(), %{String.t() => String.t()}) :: String.t()
  def fill(text, values) do
    gone = for word <- used(text), values[word] in [nil, ""], do: word

    gone
    |> Enum.reduce(text, fn word, text -> String.replace(text, ~r/\s*\{#{word}\}/, "") end)
    |> String.replace(@word, fn "{" <> word -> values[String.trim_trailing(word, "}")] end)
  end
end
