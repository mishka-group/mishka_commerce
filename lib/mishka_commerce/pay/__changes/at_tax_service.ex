# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Changes.AtTaxService do
  @moduledoc """
  Starts (`call: :collect`) or ends (`call: :stop`) a place of `MishkaCommerce.Pay.TaxRegistration` at the
  store's tax service, never inside a transaction. A place it refuses to start leaves no row, one it refuses to
  end stays, and the person reads why.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Tax, Tenant}

  # A state's sales tax is a kind of its own in the US, everywhere else it is the usual one.
  @kinds %{"US" => "state_sales_tax"}

  @impl true
  def change(changeset, opts, _context) do
    case opts[:call] do
      :collect -> changeset |> at_account() |> Changeset.after_transaction(&collect/2)
      :stop -> Changeset.before_transaction(changeset, &stop/1)
    end
  end

  defp at_account(changeset) do
    case Tax.account(changeset.tenant) do
      {:ok, account} -> Changeset.force_change_attributes(changeset, account)
      {:off, sentence} -> refused(changeset, sentence)
    end
  end

  defp collect(_changeset, {:ok, place}) do
    scope = [tenant: place.site_id, authorize?: false]

    case register(place) do
      {:ok, %{id: ref}} ->
        Ash.update(place, %{provider_ref: ref}, [action: :system_started] ++ scope)

      {:error, sentence} ->
        :ok = Ash.destroy(place, [action: :system_undo] ++ scope)
        {:error, invalid(sentence)}
    end
  end

  defp collect(_changeset, failed), do: failed

  # Some countries ask which place of supply the seller goes by and the others take none. mishka_pay knows
  # which, and says so before it asks the provider.
  defp register(%{country: country} = place) do
    attrs = %{
      provider: place.provider,
      tenant: Tenant.name(place.site_id, place.key_set),
      country: country,
      type: Map.get(@kinds, country, "standard"),
      place_of_supply_scheme: :standard
    }

    attrs = if place.region, do: Map.put(attrs, :state, place.region), else: attrs

    case MishkaPay.create_tax_registration(attrs) do
      {:error, %MishkaPay.Errors.Invalid{}} ->
        attrs
        |> Map.delete(:place_of_supply_scheme)
        |> MishkaPay.create_tax_registration()
        |> Pay.worded()

      answer ->
        Pay.worded(answer)
    end
  end

  # One the service never answered for has nothing to end there.
  defp stop(%{data: %{provider_ref: nil}} = changeset), do: stopped(changeset)

  defp stop(%{data: place} = changeset) do
    tenant = Tenant.name(place.site_id, place.key_set)

    case place.provider
         |> MishkaPay.expire_tax_registration(place.provider_ref, tenant)
         |> Pay.worded() do
      {:ok, _ended} ->
        stopped(changeset)

      {:error, sentence} ->
        refused(changeset, sentence)
    end
  end

  defp stopped(changeset),
    do:
      Changeset.force_change_attributes(changeset, %{
        state: :stopped,
        stopped_at: DateTime.utc_now()
      })

  defp refused(changeset, sentence), do: Changeset.add_error(changeset, invalid(sentence))

  defp invalid(sentence),
    do: Ash.Error.Changes.InvalidAttribute.exception(field: :country, message: sentence)
end
