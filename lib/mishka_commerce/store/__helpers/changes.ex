# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.Changes do
  @moduledoc """
  The last rows of a store's history (`MishkaCommerce.EventLog`), each as one sentence, for the card "Last changes".

  A reader sees the rows of the resources whose permission they hold, as in the CMS's Activity
  (`MishkaCmsCore.Activity.Helpers.resources_for/1`). The parts of a product, such as its variants, are written with it
  and are not told one by one: the Activity has them.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Activity.Helpers
  alias MishkaCmsCore.Activity.Sources.EventLog, as: Activity
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.EventLog
  alias MishkaCommerce.Money
  alias MishkaCommerce.Store.{SettingChange, ShownCurrency, StoreProfile}

  require Ash.Query

  @typedoc "A change: what, who (nothing for the system) and when."
  @type change :: %{id: String.t(), text: String.t(), by: String.t() | nil, at: DateTime.t()}

  @doc "The last `count` changes `viewer` may see."
  @spec last(String.t(), map(), pos_integer()) :: [change()]
  def last(site_id, viewer, count) do
    EventLog
    |> Ash.Query.filter(site_id == ^site_id and resource not in ^parts())
    |> seen_by(Helpers.resources_for(viewer))
    |> Ash.Query.sort(occurred_at: :desc, id: :desc)
    |> Ash.Query.limit(count)
    |> Ash.Query.load(actor: Ash.Query.select(MishkaCmsCore.Accounts.User, [:id, :name, :email]))
    |> Ash.read!(authorize?: false)
    |> Enum.map(&%{id: &1.id, text: text(&1), by: by(&1.actor), at: &1.occurred_at})
  end

  defp parts do
    for %{type: :has_many, destination: part} <- Ash.Resource.Info.relationships(Product),
        uniq: true,
        do: part
  end

  defp seen_by(query, :all), do: query

  defp seen_by(query, names) do
    ours =
      for resource <- Ash.Domain.Info.resources(MishkaCommerce),
          to_string(resource) in names,
          do: resource

    Ash.Query.filter(query, resource in ^ours)
  end

  @doc "What the person of an event is called: their name, else their email, and `nil` for the system."
  @spec by(term()) :: String.t() | nil
  def by(%{name: name}) when is_binary(name) and name != "", do: name
  def by(%{email: email}), do: to_string(email)
  def by(_system), do: nil

  defp text(%{resource: StoreProfile, action: action, data: data}), do: profile(action, data)

  defp text(%{resource: ShownCurrency, action: action, data: data} = event),
    do: currency(action, data, event)

  defp text(%{resource: SettingChange, data: %{"key" => key} = data}) do
    label =
      case MishkaCommerce.Settings.definition(key) do
        %{label: label} when is_binary(label) -> Settings.text(label)
        _gone -> key
      end

    case data["value"] do
      "true" -> gettext("{$setting}: on", setting: label)
      "false" -> gettext("{$setting}: off", setting: label)
      nil -> gettext("{$setting}: changed", setting: label)
      value -> gettext("{$setting}: {$value}", setting: label, value: value)
    end
  end

  defp text(event), do: Activity.entry_from_record(event).message

  defp profile(:install, _data), do: gettext("The store was made")
  defp profile(:system_set_up, _data), do: gettext("The store was set up and opened")
  defp profile(:pause, _data), do: gettext("The store was paused")
  defp profile(:open, _data), do: gettext("The store was opened")

  defp profile(:renumber, %{"order_prefix" => prefix}),
    do: gettext("Order prefix set to {$prefix}", prefix: prefix)

  defp profile(:change_currency, %{"currency" => code}),
    do: gettext("The store charges in {$currency}", currency: Money.currency_name(code))

  defp profile(_details, _data), do: gettext("The details of the store were changed")

  defp currency(:create, %{"code" => code}, _event),
    do: gettext("{$code} added as a shown currency", code: code)

  defp currency(:update, %{"rate" => rate}, _event),
    do: gettext("A rate was set to {$rate}", rate: to_string(rate))

  defp currency(:switch, %{"on" => true}, _event),
    do: gettext("Prices are shown in one more currency")

  defp currency(:switch, _data, _event), do: gettext("Prices are shown in one currency less")
  defp currency(:destroy, _data, _event), do: gettext("A shown currency was removed")
  defp currency(_action, _data, event), do: Activity.entry_from_record(event).message
end
