# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.EmailCase do
  @moduledoc """
  What an email of a plugin keeps (`MishkaCommerce.Plugin.Email`), beside the contract of every plugin:

      defmodule MyShop.HowDoYouLikeItTest do
        use MishkaCommerce.Test.EmailCase, plugin: MyShop.HowDoYouLikeIt, async: true
      end

  Its words are there in English and fit; every word in braces is one it may use; and it is written, in each language it ships, as a
  whole email with no brace left in it. The store it is on for lists it, and no other.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Mail.{Braces, EmailTemplate, Html, Kind, Plain, Sample, Templates, Writer}

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"its words are there in English, and fit", &worded/1},
      {"it is written in each language it ships", &written/1},
      {"the store it is on for has it, and no other", &listed/1}
    ]
  end

  defp worded(%{plugin: plugin}) do
    assert %{"en" => _english} = plugin.texts()

    for {language, %{heading: heading, text: text}} <- plugin.texts() do
      assert String.trim(heading) != "" and String.trim(text) != "", language

      assert String.length(heading) <= EmailTemplate.heading_length(),
             "the heading of #{language}"

      assert String.length(text) <= EmailTemplate.text_length(), "the text of #{language}"
    end
  end

  defp written(%{plugin: plugin, store: %{site: site}}) do
    {:ok, kind} = Kind.fetch(plugin.info().key, site.id)

    for {language, _words} <- plugin.texts() do
      words = Templates.written(kind, nil, language)
      assert :ok = Templates.checked(kind, words, site.id)
      {:ok, sheet} = Writer.sheet(kind, words, nil, Sample.about(kind, language, site.id))

      assert sheet.language == language
      assert Braces.used(Html.render(sheet)) == []
      assert Braces.used(Plain.render(sheet)) == []
    end
  end

  defp listed(%{plugin: plugin, store: %{site: site}, other: %{site: other}}) do
    key = plugin.info().key
    assert {:ok, %{plugin: ^plugin}} = Kind.fetch(key, site.id)
    assert :error = Kind.fetch(key, other.id)
  end
end
