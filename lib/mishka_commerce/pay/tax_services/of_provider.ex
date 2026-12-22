# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxServices.OfProvider do
  @moduledoc """
  The tax service of the store's own payment provider, through `MishkaPay.calculate_tax/1`. It is on while a
  provider that has one is connected (`MishkaCommerce.Pay.Tax.account/1`), and counts with the set of keys that
  connection is in.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.TaxService,
    key: "provider_tax",
    label: gettext_noop("The tax service of your payment provider"),
    summary: gettext_noop("It counts the tax of each cart where you are registered."),
    priority: 50

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Tax, TaxAnswer, Tenant}
  alias MishkaPay.Money, as: PayMoney

  @impl true
  def state(site_id) do
    with {:ok, _account} <- Tax.account(site_id), do: :on
  end

  @impl true
  def basis(site_id) do
    with {:ok, %{provider: provider, key_set: key_set}} <- Tax.account(site_id) do
      scope = [tenant: site_id, authorize?: false]
      %{id: id, updated_at: changed} = MishkaCommerce.pay_connection!(provider, scope)

      places =
        for %{provider: ^provider, state: state} = place when state != :stopped <-
              MishkaCommerce.tax_places!(key_set, scope),
            do: {place.country, place.region, state}

      {provider, key_set, id, DateTime.to_iso8601(changed), Enum.sort(places)}
    end
  end

  @impl true
  def calculate(request) do
    with {:ok, account} <- Tax.account(request.site_id),
         {:ok, counted} <-
           request |> attrs(account) |> MishkaPay.calculate_tax() |> Pay.worded() do
      answer(counted, request, account)
    else
      {_off_or_error, sentence} -> {:error, sentence}
    end
  end

  defp attrs(request, account) do
    behavior = if request.in_prices, do: :inclusive, else: :exclusive

    items =
      for line <- request.lines do
        %{
          reference: line.reference,
          amount: Pay.to_pay(line.amount),
          quantity: line.quantity,
          tax_behavior: behavior
        }
        |> with_code(line.tax_code)
      end

    asked = %{
      provider: account.provider,
      tenant: Tenant.name(request.site_id, account.key_set),
      items: items,
      address: request.address,
      address_source: :shipping
    }

    if request.delivery,
      do: Map.put(asked, :shipping, Pay.to_pay(request.delivery)),
      else: asked
  end

  defp with_code(item, nil), do: item
  defp with_code(item, code), do: Map.put(item, :tax_code, code)

  defp answer(counted, request, account) do
    lines =
      Enum.map(counted.items, &%{reference: &1.reference, tax_minor: minor(&1.amount_tax)})

    tax = minor(counted.tax_amount_exclusive) + minor(counted.tax_amount_inclusive)

    TaxAnswer.builder(%{
      site_id: request.site_id,
      service: "provider_tax",
      ref: counted.id,
      provider: account.provider,
      key_set: account.key_set,
      currency: request.currency,
      in_prices: request.in_prices,
      tax_minor: tax,
      delivery_minor: tax - Enum.sum_by(lines, & &1.tax_minor),
      lines: lines,
      expires_at: counted.expires_at
    })
  end

  defp minor(nil), do: 0
  defp minor(money), do: PayMoney.to_minor(money)

  @impl true
  def record(%{provider: provider, ref: ref} = answer, reference) do
    tenant = Tenant.name(answer.site_id, answer.key_set)

    with {:ok, _recorded} <-
           provider |> MishkaPay.record_tax(ref, reference, tenant) |> Pay.worded(),
         do: :ok
  end
end
