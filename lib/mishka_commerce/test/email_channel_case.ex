# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.EmailChannelCase do
  @moduledoc """
  What another way to send keeps (`MishkaCommerce.Plugin.EmailChannel`), beside the contract of every plugin:

      defmodule MyShop.TextingTest do
        use MishkaCommerce.Test.EmailChannelCase, plugin: MyShop.Texting, async: true
      end

  It is asked about a buyer with a phone, one without and one with nothing but an id: it takes the message or not, and what it takes
  it sends, refuses or asks to try again, with an answer Commerce understands. Then a paid order goes through it once, and in the
  store it is off for by email alone.

  Nothing may leave: have the plugin send to a stand-in in a test.
  """

  use ExUnit.CaseTemplate
  @behaviour MishkaCommerce.Test.PluginCase

  alias MishkaCommerce.Mail.{Kind, Letter}
  alias MishkaCommerce.Plugin.EmailChannel.Message

  using opts do
    quote do
      use MishkaCommerce.Test.PluginCase, unquote([{:checks, __MODULE__} | opts])
    end
  end

  @impl MishkaCommerce.Test.PluginCase
  def checks do
    [
      {"it takes a message or leaves it, and answers how it went", &answers/1},
      {"a store that has it on writes each buyer by it too, and no other store", &beside/1}
    ]
  end

  defp answers(%{plugin: plugin, store: %{site: site}}) do
    for %{key: email} <- Kind.own(),
        who <- [%{phone: "+1 555 0100", to: "mara@example.com"}, %{}] do
      message = struct!(Message, Map.merge(message(email), who))

      if plugin.takes?(message, site.id) do
        assert answered?(plugin.send(message, site.id)), "it answered another thing for #{email}"
      end
    end
  end

  defp message(email) do
    %{
      id: Ash.UUIDv7.generate(),
      email: email,
      language: "en",
      subject: "Your parcel is on its way",
      plain: "Your parcel is on its way.",
      text: "It left us today."
    }
  end

  defp answered?({:ok, id}), do: is_binary(id) or is_nil(id)
  defp answered?({said, sentence}) when said in [:error, :refused], do: is_binary(sentence)
  defp answered?(_other), do: false

  defp beside(%{plugin: plugin, store: %{site: site}, other: %{site: other}}) do
    channel = plugin.info().key
    facts = %{once: "one", to: "mara@example.com", phone: "+1 555 0100", language: "en"}

    for %{id: site_id} <- [site, other],
        do: {:ok, _letter} = MishkaCommerce.Mail.post(site_id, "shipped", facts)

    assert Enum.sort([channel, "email"]) == channels(site.id)
    assert ["email"] == channels(other.id)
  end

  defp channels(site_id),
    do:
      Letter
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Enum.map(& &1.channel)
      |> Enum.sort()
end
