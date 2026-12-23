# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.EmailCase do
  @moduledoc """
  What an email of a plugin keeps (`MishkaCommerce.Plugin.Email`), beside the contract of every plugin:

      defmodule MyShop.HowDoYouLikeItTest do
        use MishkaCommerce.Test.EmailCase, plugin: MyShop.HowDoYouLikeIt, async: true
      end

  It fits and is written in English as a whole email with every word in braces known and none left in it, and so it is in another language once
  somebody translates it, whichever way they write those words. The store it is on for lists it, and no other.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCmsCore.Runtime.States.SettingsState

  alias MishkaCommerce.Mail.{
    Braces,
    EmailTemplate,
    Html,
    Kind,
    Plain,
    Sample,
    Templates,
    Words,
    Writer
  }

  alias MishkaCommerce.Test.Mail

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it is written in English, with nothing left open", &written/1},
      {"it is written as it is translated", &translated/1},
      {"the store it is on for has it, and no other", &listed/1}
    ]
  end

  defp written(%{plugin: plugin, store: %{site: site}}) do
    assert {%{source: :english} = words, sheet} = drawn(plugin, "en", site.id)
    assert :ok = Templates.checked(kind(plugin, site.id), words, site.id)
    assert String.length(words.heading) in 1..EmailTemplate.heading_length()
    assert String.length(words.text) in 1..EmailTemplate.text_length()
    assert sheet.language == "en"
  end

  defp translated(%{plugin: plugin, store: %{site: site}}) do
    :ok = SettingsState.put(site.id, "site.languages", %{"value" => ["en", "de"]})
    [heading, text, button] = plugin |> kind(site.id) |> Words.of()

    Mail.translate(site.id, "de", %{
      heading => "(de) " <> heading,
      text => String.replace(text, ~r/%\{(\w+)\}/, "{$\\1}"),
      button => "(de) " <> button
    })

    assert {%{source: :translations, heading: "(de) " <> _rest}, sheet} =
             drawn(plugin, "de", site.id)

    assert sheet.language == "de"
  end

  defp kind(plugin, site_id) do
    {:ok, kind} = Kind.fetch(plugin.info().key, site_id)
    kind
  end

  defp drawn(plugin, language, site_id) do
    kind = kind(plugin, site_id)
    words = Templates.words(kind, nil, language, site_id)
    {:ok, sheet} = Writer.sheet(kind, words, nil, Sample.about(kind, language, site_id))
    assert Braces.used(Html.render(sheet)) == []
    assert Braces.used(Plain.render(sheet)) == []
    {words, sheet}
  end

  defp listed(%{plugin: plugin, store: %{site: site}, other: %{site: other}}) do
    key = plugin.info().key
    assert {:ok, %{plugin: ^plugin}} = Kind.fetch(key, site.id)
    assert :error = Kind.fetch(key, other.id)
  end
end
