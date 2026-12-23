# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Samples do
  @moduledoc """
  How a sample store (`MishkaCommerce.Dev.Samples`) is paid: its providers, a payment for each order of `orders.json`, one
  payment that waits for a person, and the place it collects tax in.

  A provider that takes cards is connected in test mode with a text that is no key and does not look like one, so nothing
  of it can reach a provider: a checkout and "Check the connection" say what to do. `docs/guides/payments-test-keys.md` says how real
  test keys are pasted.

  The place tax is collected in was never told to a tax service, so its row is written and not asked for. Kiln adds the
  tax at the checkout, as a shop of the United States does. A fee is near what a card usually costs a seller.

  A payment is not told by a provider here, so its row is written as it would be after that. Its `reference` is the number
  of the order, and `order_id/2` is the id the order's own sample takes.
  """

  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.{Money, Settings}
  alias MishkaCommerce.Pay.{Keys, Payment, TaxRegistration, Tenant}

  @no_key "a-sample-and-no-key"
  @connected %{
    "kiln" => ["stripe", "offline"],
    "matcha" => ["stripe"],
    "dar" => ["stripe", "paypal", "offline"]
  }
  @collects %{"matcha" => "JP", "dar" => "AE"}
  @methods %{
    "card" => {"stripe", "card"},
    "apple" => {"stripe", "card"},
    "konbini" => {"stripe", "konbini"},
    "paypal" => {"paypal", "paypal"},
    "bank" => {"offline", "bank_transfer"},
    "cod" => {"offline", "cash_on_delivery"}
  }
  @statuses %{
    "paid" => :paid,
    "part" => :paid,
    "disputed" => :paid,
    "pending" => :pending,
    "cod" => :pending,
    "failed" => :failed,
    "partial" => :partially_refunded,
    "refunded" => :refunded
  }

  @taken [:paid, :partially_refunded, :refunded]
  @risks %{"look" => "elevated", "high" => "highest"}

  @doc "The risk the provider finds in the payment of a sample order, in the words of a provider."
  @spec risk(map()) :: String.t()
  def risk(%{"risk" => %{"level" => level}}), do: Map.fetch!(@risks, level)
  def risk(_nothing_odd), do: "normal"

  @doc "Connects the providers and writes the payments the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{store: %{key: key}} = sample) do
    scope = [tenant: sample.site_id, actor: sample.actor]
    held = scope |> MishkaCommerce.pay_connections!() |> Enum.map(& &1.provider)

    for provider <- Map.fetch!(@connected, key) -- held,
        Keys.module_of(provider),
        do: connect(provider, scope)

    if held == [], do: prices(key, sample)
    collect(@collects[key], sample, scope)
    filled = Samples.fill(sample, "orders", Payment, {"number", :reference}, &pay(&1, sample))
    if filled.made > 0 and key == "kiln", do: wait_for_a_person(sample)
    filled
  end

  defp connect("offline", scope),
    do: MishkaCommerce.connect_provider!(%{provider: "offline"}, scope)

  defp connect("paypal", scope), do: connect("paypal", %{"publishable_key" => @no_key}, scope)
  defp connect(provider, scope), do: connect(provider, %{}, scope)

  defp connect(provider, more, scope) do
    keys = Map.merge(%{"secret_key" => @no_key, "webhook_secret" => @no_key}, more)
    MishkaCommerce.connect_provider!(%{provider: provider, mode: :test, test_keys: keys}, scope)
  end

  defp prices("kiln", %{site_id: site_id, actor: actor}),
    do: {:ok, _kept} = Settings.put(actor, "commerce.tax.in_prices", false, site_id)

  defp prices(_others, _sample), do: :ok

  defp collect(nil, _sample, _scope), do: :ok

  defp collect(country, %{site_id: site_id} = sample, scope) do
    if MishkaCommerce.tax_registrations!(scope) == [] do
      Ash.Seed.seed!(
        TaxRegistration,
        %{
          site_id: site_id,
          country: country,
          state: :collecting,
          provider: "stripe",
          key_set: :test,
          started_at: Samples.ago(sample, 90, :day)
        },
        tenant: site_id
      )
    end
  end

  defp pay(%{"method" => method, "number" => number} = row, sample) do
    {provider, way} = Map.fetch!(@methods, method)
    status = Map.fetch!(@statuses, row["payment"])
    at = Samples.ago(sample, row["placed_minutes_ago"], :minute)

    if row["late"], do: came_late(sample, row)

    write(sample, row["paid_minor"] || row["total_minor"], %{
      provider: provider,
      way: way,
      reference: number,
      key_set: if(row["test"], do: :test, else: :live),
      status: status,
      refunded_minor: row["refunded_minor"],
      failure_code: if(status == :failed, do: "insufficient_funds"),
      disputed: row["payment"] == "disputed",
      risk_level: if(status in @taken, do: risk(row)),
      order_id: order_id(sample.site_id, number),
      needs: nil,
      provider_created_at: at
    })
  end

  defp wait_for_a_person(sample) do
    write(sample, 6400, %{
      provider: "stripe",
      way: "card",
      reference: "changed-cart",
      key_set: :live,
      status: :paid,
      refunded_minor: 0,
      needs: :superseded,
      provider_created_at: Samples.ago(sample, 95, :minute)
    })
  end

  defp came_late(sample, %{"number" => number, "total_minor" => minor}) do
    write(sample, minor, %{
      provider: "stripe",
      way: "card",
      reference: number <> "-late",
      key_set: :live,
      status: :paid,
      refunded_minor: 0,
      risk_level: "normal",
      needs: :order_ended,
      late_order_id: order_id(sample.site_id, number),
      provider_created_at: Samples.ago(sample, 200, :minute)
    })
  end

  defp write(%{site_id: site_id, store: %{currency: currency}}, minor, facts) do
    {refunded, facts} = Map.pop!(facts, :refunded_minor)
    taken? = facts.status in @taken
    amount = decimal(minor, currency)

    row =
      Map.merge(facts, %{
        site_id: site_id,
        tenant: Tenant.name(site_id, facts.key_set),
        provider_id: "sample-" <> facts.reference,
        amount: amount,
        amount_refunded: decimal(refunded, currency),
        amount_captured: if(taken?, do: amount),
        currency: currency,
        fee_minor: if(taken? and facts.provider != "offline", do: fee(minor)),
        synced_at: facts.provider_created_at,
        needs_since: facts.provider_created_at,
        drive_at: nil
      })

    Ash.Seed.seed!(Payment, row, tenant: site_id)
  end

  defp decimal(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    MishkaCommerce.Pay.to_pay(money).amount
  end

  defp fee(minor), do: div(minor * 29, 1000)

  @doc "The id of the sample order `number` of a store, the same at every seed."
  @spec order_id(String.t(), String.t()) :: String.t()
  def order_id(site_id, number) do
    <<a::48, _version::4, b::12, _variant::2, c::62, _rest::binary>> =
      :crypto.hash(:sha256, "sample order " <> site_id <> number)

    Ecto.UUID.load!(<<a::48, 8::4, b::12, 2::2, c::62>>)
  end
end
