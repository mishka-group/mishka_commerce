# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.HookWords do
  @moduledoc "What the card and the form of a webhook say on Developers (`MishkaCommerce.Extend.Webhook`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Extend.Changes.Reckon
  alias MishkaCommerce.Extend.Outward
  alias MishkaCommerceWeb.Design

  @often 0.9

  @doc "The host a webhook calls."
  @spec host(map() | String.t()) :: String.t()
  def host(%{secret_url: url}), do: host(url)
  def host(url), do: URI.parse(url).host || url

  @doc "The card of `hook`."
  @spec entry(map(), map()) :: map()
  def entry(hook, _state) do
    rate = rate(hook)

    %{
      url: hook.secret_url,
      note: note(hook),
      pill: pill(hook, rate),
      events: hook.events,
      off?: not hook.on,
      part: rate,
      shown: arrived(hook, rate),
      weak?: rate != nil and rate < @often
    }
  end

  @doc "The share of the calls of 30 days that arrived, or nothing while none was sent."
  @spec rate(map()) :: float() | nil
  def rate(%{sent: sent, lost: lost}) when sent + lost > 0, do: sent / (sent + lost)
  def rate(_no_call), do: nil

  defp note(%{on: false, off_why: :no_answer}),
    do:
      gettext(
        "turned off by itself: the last {$count} calls got no answer. Turn it on when it answers again.",
        count: Reckon.most()
      )

  defp note(%{last_at: nil, inserted_at: at}),
    do: gettext("added {$ago}, nothing sent yet", ago: Localized.ago(at))

  defp note(%{last_at: at, took: nil}), do: gettext("last call {$ago}", ago: Localized.ago(at))

  defp note(%{last_at: at, took: took}),
    do: gettext("last call {$ago}, answers in {$time}", ago: Localized.ago(at), time: time(took))

  defp pill(%{on: false, off_why: :no_answer}, _rate),
    do: Design.pill(:bad, gettext("Turned off by itself"))

  defp pill(%{on: false}, _rate), do: Design.pill(:mute, gettext("Off"))
  defp pill(%{last_state: :lost}, nil), do: Design.pill(:bad, gettext("No answer"))
  defp pill(%{last_state: nil}, _rate), do: Design.pill(:info, gettext("New"))
  defp pill(_hook, nil), do: Design.pill(:ok, gettext("Answers"))
  defp pill(_hook, rate) when rate < @often, do: Design.pill(:bad, gettext("Fails often"))
  defp pill(_hook, _rate), do: Design.pill(:ok, gettext("Answers"))

  defp arrived(_hook, nil), do: gettext("none sent yet")

  defp arrived(%{sent: sent, lost: lost}, rate) do
    gettext("{$percent} of {$count}",
      percent: Localized.number(rate, format: :percent),
      count: sent + lost
    )
  end

  @doc "How long something took."
  @spec time(number()) :: String.t()
  def time(ms) when ms >= 1000,
    do: gettext("{$seconds} s", seconds: Float.round(ms / 1000, 1))

  def time(ms), do: gettext("{$ms} ms", ms: round(ms))

  @doc "The switch of a webhook."
  @spec switch(map()) :: map()
  def switch(hook),
    do: %{id: hook.id, on: hook.on, label: gettext("Send events to {$host}", host: host(hook))}

  @doc "The events a webhook can be told, as the choices of the form: those that are sent now."
  @spec choices(map()) :: [{String.t(), String.t()}]
  def choices(_state), do: Enum.map(Outward.told(), &{"#{&1} · #{Outward.label(&1)}", &1})

  @doc "Whether the form adds a webhook."
  @spec new?(map()) :: boolean()
  def new?(%{mode: mode}), do: mode == :create

  @doc "The line over the button of the form."
  @spec signed() :: String.t()
  def signed do
    gettext(
      "Each call carries a signature made with the secret of this webhook, so your server can check that it came from Commerce. The secret is shown once, right after you add the webhook, and you can make a new one any time."
    )
  end

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty do
    gettext(
      "With a webhook another system hears of an order the moment it is placed, without asking again and again."
    )
  end
end
