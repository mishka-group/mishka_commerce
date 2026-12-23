# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.Changes do
  @moduledoc """
  The last rows of a store's history (`MishkaCommerce.EventLog`), each as one sentence
  (`MishkaCommerce.Store.Helpers.ChangeWords`), for the card "Last changes".

  A reader sees the rows of the resources whose permission they hold, as in the CMS's Activity
  (`MishkaCmsCore.Activity.Helpers.resources_for/1`). The parts of a product, such as its variants, are written with it
  and are not told one by one: the Activity has them.
  """

  alias Ash.Resource.Info
  alias MishkaCmsCore.Activity.Helpers
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerce.Countries
  alias MishkaCommerce.EventLog
  alias MishkaCommerce.Pay.{Connection, TaxRegistration, Way}
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaCommerce.Resources.Calculations.DoneBy
  alias MishkaCommerce.Store.Helpers.ChangeWords
  alias MishkaCommerce.Store.ShownCurrency
  alias MishkaPay.Provider

  require Ash.Query

  @typedoc "A change: what, in which area of the shop, who (nothing for the system) and when."
  @type change :: %{
          id: String.t(),
          text: String.t(),
          area: String.t(),
          by: DoneBy.t() | nil,
          at: DateTime.t()
        }

  @doc "The last `count` changes `viewer` may see."
  @spec last(String.t(), map(), pos_integer()) :: [change()]
  def last(site_id, viewer, count) do
    EventLog
    |> Ash.Query.filter(site_id == ^site_id and resource not in ^parts())
    |> seen_by(Helpers.resources_for(viewer))
    |> Ash.Query.sort(occurred_at: :desc, id: :desc)
    |> Ash.Query.limit(count)
    |> Ash.Query.load(:done_by)
    |> Ash.read!(actor: viewer, authorize?: false)
    |> in_words(site_id)
  end

  defp in_words(events, site_id) do
    names = names(events, site_id)

    for %{id: id, record_id: record_id} = event <- events do
      %{
        id: id,
        text: ChangeWords.text(event, names[record_id]),
        area: ChangeWords.area(event),
        by: event.done_by,
        at: event.occurred_at
      }
    end
  end

  defp parts do
    for %{type: :has_many, destination: part} <- Info.relationships(Product),
        uniq: true,
        do: part
  end

  defp seen_by(query, :all), do: query

  defp seen_by(query, names) do
    resources = Enum.map(names, &String.to_existing_atom/1)
    Ash.Query.filter(query, resource in ^resources)
  end

  # What each row is about, by its id. A currency that was removed is named by the row that added it.
  defp names(events, site_id) do
    ids = Enum.group_by(events, & &1.resource, & &1.record_id)

    Enum.reduce(ids, %{}, fn {resource, of}, named ->
      Map.merge(named, names(resource, Enum.uniq(of), site_id))
    end)
  end

  defp names(ShownCurrency, ids, site_id) do
    EventLog
    |> Ash.Query.filter(
      site_id == ^site_id and resource == ShownCurrency and action == :create and
        record_id in ^ids
    )
    |> Ash.read!(authorize?: false)
    |> Map.new(&{&1.record_id, &1.data["code"]})
  end

  defp names(Product, ids, site_id) do
    Product
    |> Ash.Query.filter(id in ^ids)
    |> Ash.Query.load(name_in: %{language: Languages.primary(site_id)})
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Map.new(&{&1.id, &1.name_in})
  end

  defp names(resource, ids, site_id) do
    if field = named_by(resource) do
      resource
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.load(field)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.id, name(&1, Map.fetch!(&1, field))})
    else
      %{}
    end
  end

  defp named_by(resource),
    do: Enum.find([:label, :name, :country, :provider], &Info.public_field(resource, &1))

  defp name(%Way{} = way, _provider),
    do: way.provider |> PayWay.find(way.method, way.site_id) |> way_name(way)

  defp name(%Connection{}, provider), do: Provider.label_of(provider)
  defp name(%TaxRegistration{}, country), do: Countries.name(country)
  defp name(_named, name), do: name

  defp way_name({:ok, plugin}, _way), do: plugin.info().label
  defp way_name(_off_or_gone, %{provider: provider}), do: Provider.label_of(provider)
end
