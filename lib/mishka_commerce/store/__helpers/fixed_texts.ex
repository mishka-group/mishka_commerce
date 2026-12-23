# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.FixedTexts do
  @moduledoc """
  How many of the fixed texts of Commerce (its buttons, the cart, the checkout) are translated in a language. Commerce has them in
  English alone. The translations are the site's: whoever runs it gathers the texts into its Gettext catalogue with
  `mix mishka_cms_core.gettext.collect` and translates them there, and there they are counted.

  The catalogue is part of the build, so each language is counted once and kept until the next start. The first
  count reads files: ask it away from the page's own process.
  """

  alias Expo.Message
  alias MishkaCmsCore.Gettext, as: Catalogue
  alias MishkaCmsCore.Runtime.Languages

  @ours "mishka_commerce/lib/"

  @doc "`{written, all}` for `language`. `{0, 0}` while the site has collected none."
  @spec count(String.t()) :: {non_neg_integer(), non_neg_integer()}
  def count(language) do
    backend = Catalogue.site_backend()
    key = {__MODULE__, backend, language}

    case :persistent_term.get(key, nil) do
      nil ->
        backend
        |> folder()
        |> count(locale(language, backend))
        |> tap(&:persistent_term.put(key, &1))

      counted ->
        counted
    end
  end

  @doc "The count of one locale in the catalogue folder `folder`."
  @spec count(String.t(), String.t()) :: {non_neg_integer(), non_neg_integer()}
  def count(folder, "en"), do: folder |> messages("en") |> length() |> then(&{&1, &1})

  def count(folder, locale) do
    all = messages(folder, "en")
    written = folder |> messages(locale) |> Enum.filter(&written?/1) |> MapSet.new(&Message.key/1)
    {Enum.count(all, &(Message.key(&1) in written)), length(all)}
  end

  defp folder(backend),
    do: Application.app_dir(backend.__gettext__(:otp_app), backend.__gettext__(:priv))

  defp locale("en" <> _region, _backend), do: "en"
  defp locale(language, backend), do: Languages.gettext_locale(language, backend)

  defp messages(folder, locale) do
    for path <- Path.wildcard(Path.join([folder, locale, "LC_MESSAGES", "*.po"])),
        {:ok, %{messages: messages}} <- [Expo.PO.parse_file(path)],
        %{obsolete: false} = message <- messages,
        ours?(message),
        do: message
  end

  defp ours?(%{references: references}) do
    references
    |> List.flatten()
    |> Enum.any?(fn
      {file, _line} -> String.contains?(file, @ours)
      file -> String.contains?(file, @ours)
    end)
  end

  defp written?(%Message.Singular{msgstr: text}), do: IO.iodata_to_binary(text) != ""

  defp written?(%Message.Plural{msgstr: texts}),
    do: texts != %{} and Enum.all?(texts, fn {_form, text} -> IO.iodata_to_binary(text) != "" end)
end
