# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Samples do
  @moduledoc """
  How a sample store (`MishkaCommerce.Dev.Samples`) is paid: its providers, a payment for each order of `orders.json`, one
  payment that waits for a person, and the place it collects tax in.

  A provider that takes cards is connected in test mode with no key, which no person can do, so nothing of a sample store reaches a
  provider: a checkout, the tax of an order and "Check the connection" say what to do. One an older seed gave the text `@no_key` loses it. `docs/guides/payments-test-keys.md` says how real
  test keys are pasted.

  The place tax is collected in was never told to a tax service, so its row is written and not asked for. Kiln adds the
  tax at the checkout, as a shop of the United States does. A fee is near what a card usually costs a seller.

  A payment by hand is in the store's own book too (`MishkaCommerce.Pay.OfflinePayment`), under an id of that book, so a person can say that
  its money came. A row an older seed wrote without that is mended by the next one.

  With a mishka_pay that has no payment by hand, an order of the data that is paid so is paid by card (`Dev.Samples.rows/2`).

  A payment is not told by a provider here, so its row is written as it would be after that. Its `reference` is the number
  of the order, and `order_id/2` is the id the order's own sample takes.
  """

  require Ash.Query

  alias MishkaCommerce.{Amount, Settings}
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Pay.{Checkout, Connection, Keys, Payment, TaxRegistration, Tenant, Way}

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
    "part" => :pending,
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

    keyless(sample)
    if held == [], do: prices(key, sample)
    collect(@collects[key], sample, scope)
    filled = Samples.fill(sample, "orders", Payment, {"number", :reference}, &pay(&1, sample))
    if filled.made > 0 and key == "kiln", do: wait_for_a_person(sample)
    mend(sample)
    filled
  end

  defp mend(%{site_id: site_id} = sample) do
    rows = Map.new(Samples.rows(sample, "orders"), &{&1["number"], &1})

    unbooked =
      Payment
      |> Ash.Query.filter(provider == "offline" and contains(provider_id, "sample-"))
      |> Ash.read!(tenant: site_id, authorize?: false)

    for %{reference: number} = payment <- unbooked, row = rows[number] do
      facts = row |> facts(sample, payment.provider_created_at) |> booked(sample)
      Ash.Seed.update!(payment, facts, tenant: site_id)
      if facts.status == :pending, do: waited_for(payment.order_id, site_id)
    end
  end

  defp waited_for(order_id, site_id) do
    Checkout
    |> Ash.Query.filter(order_id == ^order_id and by_hand and state == :settled)
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> Enum.each(&Ash.Seed.update!(&1, %{state: :waiting}, tenant: site_id))
  end

  defp connect("offline", scope),
    do: MishkaCommerce.connect_provider!(%{provider: "offline"}, scope)

  defp connect(provider, scope) do
    site_id = Keyword.fetch!(scope, :tenant)

    Ash.Seed.seed!(
      Connection,
      %{
        site_id: site_id,
        provider: provider,
        state: :on,
        mode: :test,
        connected_at: DateTime.utc_now()
      },
      tenant: site_id
    )

    :ok = Way.keep(provider, site_id)
  end

  defp keyless(%{site_id: site_id}) do
    for %{test_keys: %{"secret_key" => key}} = connection <-
          Ash.read!(Connection, tenant: site_id, authorize?: false),
        Secret.open(key, Secret.place(connection, :test_keys, "secret_key")) == {:ok, @no_key},
        do: Ash.Seed.update!(connection, %{test_keys: %{}}, tenant: site_id)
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

  defp pay(row, sample) do
    if row["late"], do: came_late(sample, row)
    at = Samples.ago(sample, row["placed_minutes_ago"], :minute)
    row |> facts(sample, at) |> booked(sample) |> write(sample)
  end

  defp facts(%{"method" => method, "number" => number} = row, sample, at) do
    {provider, way} = Map.fetch!(@methods, method)
    status = Map.fetch!(@statuses, row["payment"])
    total = row["total"]

    whole(sample, total, %{
      provider: provider,
      way: way,
      reference: number,
      key_set: if(row["test"], do: :test, else: :live),
      status: status,
      came: if(status in @taken, do: total, else: row["paid"]),
      refunded: row["refunded"],
      failure_code: if(status == :failed, do: "insufficient_funds"),
      disputed: row["payment"] == "disputed",
      risk_level: if(status in @taken, do: risk(row)),
      order_id: order_id(sample.site_id, number),
      needs: nil,
      provider_created_at: at
    })
  end

  defp wait_for_a_person(sample) do
    sample
    |> whole(64, %{
      provider: "stripe",
      way: "card",
      reference: "changed-cart",
      key_set: :live,
      status: :paid,
      came: 64,
      refunded: 0,
      needs: :superseded,
      provider_created_at: Samples.ago(sample, 95, :minute)
    })
    |> write(sample)
  end

  defp came_late(sample, %{"number" => number, "total" => total}) do
    sample
    |> whole(total, %{
      provider: "stripe",
      way: "card",
      reference: number <> "-late",
      key_set: :live,
      status: :paid,
      came: total,
      refunded: 0,
      risk_level: "normal",
      needs: :order_ended,
      late_order_id: order_id(sample.site_id, number),
      provider_created_at: Samples.ago(sample, 200, :minute)
    })
    |> write(sample)
  end

  defp whole(%{site_id: site_id, store: %{currency: currency}}, total, facts) do
    {refunded, facts} = Map.pop!(facts, :refunded)
    {came, facts} = Map.pop!(facts, :came)

    Map.merge(facts, %{
      site_id: site_id,
      tenant: Tenant.name(site_id, facts.key_set),
      provider_id: "sample-" <> facts.reference,
      amount: Amount.of(currency, total).amount,
      amount_refunded: Amount.of(currency, refunded).amount,
      amount_captured: came && Amount.of(currency, came).amount,
      currency: currency,
      fee: fee(facts, Amount.of(currency, total)),
      synced_at: facts.provider_created_at,
      needs_since: facts.provider_created_at,
      drive_at: nil
    })
  end

  defp write(row, %{site_id: site_id}), do: Ash.Seed.seed!(Payment, row, tenant: site_id)

  defp booked(%{provider: "offline"} = row, sample), do: in_the_book(row, sample)
  defp booked(row, _sample), do: row

  if :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds() do
    alias MishkaPay.MoneyReceived
    alias MishkaPay.Providers.Offline.Ledger

    defp in_the_book(%{provider: "offline"} = row, %{actor: %{name: by}}) do
      new = %Ledger{
        id: book_id(row),
        tenant: row.tenant,
        request_key: book_id(row),
        reference: row.reference,
        amount: Amount.of(row.currency, row.amount),
        method: row.way,
        opened_at: row.provider_created_at,
        livemode: row.key_set == :live
      }

      {:ok, kept} = new |> with_money(row, by) |> MishkaCommerce.Pay.OfflinePayment.open_payment()
      %{row | provider_id: kept.id}
    end

    defp with_money(new, %{amount_captured: nil}, _by), do: new

    defp with_money(new, %{amount_captured: came} = row, by) do
      money = %MoneyReceived{
        provider: "offline",
        payment_id: new.id,
        amount: Amount.of(row.currency, came),
        reference: row.reference,
        by: by,
        received_at: row.provider_created_at
      }

      {:ok, taken, _number} = Ledger.received(new, money)
      taken
    end

    defp book_id(%{site_id: site_id, reference: number}) do
      text =
        :sha256
        |> :crypto.hash("sample payment " <> site_id <> number)
        |> Base.encode32(case: :lower)

      "off_" <> binary_part(text, 0, 26)
    end
  else
    defp in_the_book(row, _sample), do: row
  end

  defp fee(%{status: status, provider: provider}, amount)
       when status in @taken and provider != "offline",
       do: Amount.percent(amount, "2.9")

  defp fee(_nothing_taken, _amount), do: nil

  @doc "The id of the sample order `number` of a store, the same at every seed."
  @spec order_id(String.t(), String.t()) :: String.t()
  def order_id(site_id, number) do
    <<a::48, _version::4, b::12, _variant::2, c::62, _rest::binary>> =
      :crypto.hash(:sha256, "sample order " <> site_id <> number)

    Ecto.UUID.load!(<<a::48, 8::4, b::12, 2::2, c::62>>)
  end
end
