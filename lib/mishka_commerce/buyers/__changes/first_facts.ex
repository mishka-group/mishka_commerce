# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.FirstFacts do
  @moduledoc """
  What the staff fills in as they add a customer beside who it is: a city and a country, which become the first
  address, one tag, and whether the person said yes to news by email. All in the transaction of the customer.

  Neither a city nor a country is an address alone, so one without the other is refused and never dropped.

  The yes is written under the person who ticked it.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.{Address, Consent, Helpers}
  alias MishkaCommerce.Buyers.Changes.Tagged

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> tagged(changeset |> Changeset.get_argument(:tag) |> to_string() |> Helpers.tag())
    |> placed()
    |> Changeset.after_action(fn changeset, customer ->
      with {:ok, _address} <- address(changeset, customer),
           {:ok, _consent} <- consent(changeset, customer, actor),
           do: {:ok, customer}
    end)
  end

  defp tagged(changeset, ""), do: changeset

  defp tagged(changeset, tag) do
    case Tagged.problem(tag) do
      nil -> Changeset.force_change_attribute(changeset, :tags, [tag])
      message -> Changeset.add_error(changeset, field: :tag, message: message)
    end
  end

  defp placed(changeset) do
    case {typed(changeset, :city), typed(changeset, :country)} do
      {city, nil} when is_binary(city) ->
        Changeset.add_error(changeset,
          field: :country,
          message: dgettext_noop("errors", "is needed with a city")
        )

      {nil, country} when is_binary(country) ->
        Changeset.add_error(changeset,
          field: :city,
          message: dgettext_noop("errors", "Add a city to keep the country.")
        )

      _whole_or_none ->
        changeset
    end
  end

  defp typed(changeset, name) do
    case changeset |> Changeset.get_argument(name) |> to_string() |> String.trim() do
      "" -> nil
      text -> text
    end
  end

  defp address(changeset, customer) do
    case typed(changeset, :city) do
      nil ->
        {:ok, nil}

      city ->
        made(Address, :system_add, customer, %{
          city: city,
          country: typed(changeset, :country),
          default_ship: true
        })
    end
  end

  defp consent(changeset, %{site_id: site_id} = customer, actor) do
    if Changeset.get_argument(changeset, :agreed) do
      Consent
      |> Changeset.for_create(:give, %{customer_id: customer.id, kind: :email},
        tenant: site_id,
        actor: actor,
        authorize?: false
      )
      |> Ash.create()
    else
      {:ok, nil}
    end
  end

  defp made(resource, action, %{id: id, site_id: site_id}, facts) do
    resource
    |> Changeset.for_create(action, Map.put(facts, :customer_id, id),
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end
end
