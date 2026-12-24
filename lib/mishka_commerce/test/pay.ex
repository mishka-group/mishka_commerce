# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Pay do
  @moduledoc """
  The verbs of a test about money (`MishkaCommerce.Test.World`): a store with a provider, what that provider
  answers, and what it sends.

      import MishkaCommerce.Test.Pay

      world()
      |> store(:kiln)
      |> connected("stripe")
      |> bank(%{"pi_1" => 1999})
      |> message("payment_intent.succeeded", "pi_1")
      |> worked()
      |> assert_paid("pi_1", 1999)

  The keys are made for each store, so a test sees when one is used for another. They go through the store's
  own connection and Commerce's keys plugin, as in a shop, and `bank/2` answers every call mishka_pay makes for
  the test: nothing leaves the machine.

  Its tax service takes a tenth of everything, so a test can count the tax itself.
  """

  import ExUnit.Assertions
  import MishkaCommerce.Test.World

  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Pay.{InboxEvent, Keys, Payment, TaxRegistration, Tenant}
  alias MishkaCommerce.Test.{Sales, World}
  alias MishkaPay.Money, as: PayMoney
  alias MishkaPay.Test, as: PayTest

  @controller MishkaCommerceWeb.WebhookController

  @doc """
  Connects `provider` in the current store, with both sets of keys unless `sets:` names one, in the mode
  `mode:` (`:test`). The keys are kept in the world (`key/3`), and the row (`connection/2`).
  """
  @spec connected(World.t(), String.t(), keyword()) :: World.t()
  def connected(world, provider \\ "stripe", opts \\ []) do
    sets = Keyword.get(opts, :sets, [:test, :live])
    keys = Map.new(sets, &{&1, made_up(provider, &1)})

    attrs = %{
      provider: provider,
      mode: opts[:mode] || :test,
      test_keys: keys[:test] || %{},
      live_keys: keys[:live] || %{}
    }

    connection =
      MishkaCommerce.connect_provider!(attrs, tenant: site_id(world), authorize?: false)

    id = site_id(world)
    world |> thing({:keys, id, provider}, keys) |> thing({:connection, id, provider}, connection)
  end

  @doc """
  Whether the mishka_pay under test has a payment by hand. The lab tests an unreleased one that does and CI the release, so a test that
  connects `"offline"` stands in `if by_hand?() do`.
  """
  @spec by_hand?() :: boolean()
  def by_hand?, do: Keys.by_hand?("offline")

  @doc "Keys nobody has: random, and written as the provider writes its own."
  @spec made_up(String.t(), :test | :live) :: map()
  def made_up("offline", _set), do: %{}

  def made_up(_provider, set) do
    %{
      "secret_key" => "sk_#{set}_#{random()}",
      "publishable_key" => "pk_#{set}_#{random()}",
      "webhook_secret" => "whsec_#{random()}"
    }
  end

  defp random, do: 12 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)

  @doc "One key of the current store: `key(world, :test, \"webhook_secret\")`."
  @spec key(World.t(), :test | :live, String.t()) :: String.t()
  def key(world, set, name),
    do: world |> thing({:keys, site_id(world), "stripe"}) |> get_in([set, name])

  @doc "The current store's connection with `provider`, as `connected/3` made it."
  @spec connection(World.t(), String.t()) :: struct()
  def connection(world, provider \\ "stripe"),
    do: thing(world, {:connection, site_id(world), provider})

  @doc "So many of the smallest unit of `currency`, as a provider writes an amount: `money(1999)` is $19.99."
  @spec money(integer(), String.t()) :: Money.t()
  def money(minor, currency \\ "USD") do
    {:ok, money} = PayMoney.signed_from_minor(minor, currency)
    money
  end

  @doc "The other way round: `minor(Money.new(:USD, \"19.99\"))` is 1999."
  @spec minor(Money.t()) :: integer()
  def minor(%Money{} = money), do: PayMoney.to_minor(money)

  @doc """
  What a buyer buys for `minor` in all: one thing, sent by post, with what `more` says. With `:tax`, an answer of the tax service, the
  tax is on it.
  """
  @spec bought(non_neg_integer(), String.t(), map()) :: Snapshot.t()
  def bought(minor, currency \\ "USD", more \\ %{}) do
    {tax, more} = Map.pop(more, :tax)
    total = money(minor, currency)
    {counted, included} = if tax, do: {tax.tax, tax.in_prices}, else: {money(0, currency), false}
    costs = if included, do: total, else: Money.sub!(total, counted)
    line = %{reference: "one", name: "Mug", quantity: 1, unit: costs, total: costs}

    {:ok, snapshot} =
      %{currency: currency, items: costs, total: total}
      |> Map.merge(%{lines: [line], tax_total: counted, tax_included: included})
      |> Map.merge(%{ship_to: %{country: "US"}, delivery: %{key: "rate:post", name: "By post"}})
      |> Map.merge(more)
      |> Sales.in_money(currency)
      |> Snapshot.builder()

    snapshot
  end

  @doc """
  What the provider holds: payments by their id, each an amount in the smallest unit or a map of what is not
  usual about it. Each request it gets is sent to the test as `{:asked, method, path, key, params}`.
  """
  @spec bank(World.t(), map()) :: World.t()
  def bank(world, payments \\ %{}) do
    test = self()
    PayTest.stub_http(&answered(&1, payments, test))
    world
  end

  defp answered(conn, payments, test) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)
    params = URI.decode_query(body)
    ["Bearer " <> key] = Plug.Conn.get_req_header(conn, "authorization")
    send(test, {:asked, conn.method, conn.request_path, key, params})
    Req.Test.json(conn, reply(conn.method, conn.path_info, params, payments))
  end

  defp reply("GET", ["v1", "payment_intents", id], _params, payments) do
    PayTest.stripe_object(:payment_intent, payment(id, Map.get(payments, id, 1999)))
  end

  defp reply("POST", ["v1", "checkout", "sessions"], params, _payments) do
    %{
      "object" => "checkout.session",
      "id" => "cs_" <> random(),
      "status" => "open",
      "url" => "https://pay.test/c",
      "client_reference_id" => params["client_reference_id"],
      "currency" => params["line_items[0][price_data][currency]"]
    }
  end

  defp reply("POST", ["v1", "refunds"], params, _payments) do
    %{
      "object" => "refund",
      "id" => "re_" <> random(),
      "status" => "succeeded",
      "payment_intent" => params["payment_intent"],
      "amount" => String.to_integer(params["amount"]),
      "currency" => "usd",
      "created" => System.system_time(:second)
    }
  end

  defp reply("POST", ["v1", "tax", "calculations"], params, _payments) do
    lines =
      for index <- 0..99,
          reference = params["line_items[#{index}][reference]"],
          do: tax_line(reference, params["line_items[#{index}][amount]"])

    shipping = tenth(params["shipping_cost[amount]"] || "0")
    tax = shipping + Enum.sum_by(lines, & &1["amount_tax"])
    inside? = params["line_items[0][tax_behavior]"] == "inclusive"

    %{
      "id" => "taxcalc_" <> random(),
      "currency" => params["currency"],
      "customer_details" => %{
        "address" => %{"country" => params["customer_details[address][country]"]},
        "address_source" => "shipping"
      },
      "line_items" => %{"data" => lines},
      "tax_amount_exclusive" => if(inside?, do: 0, else: tax),
      "tax_amount_inclusive" => if(inside?, do: tax, else: 0),
      "amount_total" => 1000,
      "expires_at" => System.system_time(:second) + 3600
    }
  end

  defp reply("POST", ["v1", "tax", "registrations"], params, _payments) do
    %{
      "id" => "taxreg_" <> random(),
      "country" => params["country"],
      "status" => "active",
      "country_options" => %{String.downcase(params["country"]) => %{"type" => "standard"}}
    }
  end

  defp reply("POST", ["v1", "tax", "registrations", id], _params, _payments),
    do: %{"id" => id, "country" => "DE", "status" => "expired"}

  defp reply(_method, _path, _params, _payments), do: %{"object" => "list", "data" => []}

  defp tax_line(reference, amount) do
    %{
      "id" => "tax_li_" <> random(),
      "reference" => reference,
      "amount" => String.to_integer(amount),
      "amount_tax" => tenth(amount),
      "quantity" => 1
    }
  end

  defp tenth(amount), do: amount |> String.to_integer() |> div(10)

  defp payment(id, amount) when is_integer(amount), do: payment(id, %{"amount" => amount})

  defp payment(id, said),
    do: Map.merge(%{"id" => id, "created" => System.system_time(:second)}, said)

  @doc "The job comes to every tax place that waits for it, however long it was to wait, in the store `site_id`."
  @spec tax_tended(String.t()) :: :ok
  def tax_tended(site_id) do
    for %{tend_at: %DateTime{}} = place <-
          Ash.read!(TaxRegistration, tenant: site_id, authorize?: false),
        do: Ash.update!(place, %{}, action: :tend, authorize?: false)

    :ok
  end

  @doc """
  The provider sends the current store a message about the payment `id`, and the answer's status is kept as the
  last step's. `set:` is whose address and secret (`:test`), `to:` another address, `secret:` another secret,
  `event_id:` and `at:` the message's own id and time, `body:` other bytes than the signed ones.
  """
  @spec message(World.t(), String.t(), String.t(), keyword()) :: World.t()
  def message(world, type, id, opts \\ []) do
    act(world, "is told #{type}", fn world -> {:ok, post(world, type, id, opts).status} end)
  end

  @doc "The same, answering the connection."
  @spec post(World.t(), String.t(), String.t(), keyword()) :: Plug.Conn.t()
  def post(world, type, id, opts) do
    set = Keyword.get(opts, :set, :test)
    secret = Keyword.get_lazy(opts, :secret, fn -> key(world, set, "webhook_secret") end)
    tenant = Keyword.get_lazy(opts, :to, fn -> Tenant.name(site_id(world), set) end)

    signed =
      opts
      |> Keyword.take([:at])
      |> Keyword.merge(id: opts[:event_id] || "evt_" <> random(), livemode: set == :live)

    object = PayTest.stripe_object(:payment_intent, payment(id, 1999))
    {body, headers} = PayTest.signed_event(type, object, secret, signed)
    params = %{"provider" => "stripe", "tenant" => tenant}

    headers
    |> Enum.reduce(
      Plug.Test.conn(:post, "/webhooks/commerce/stripe/#{tenant}", opts[:body] || body),
      fn {name, value}, conn -> Plug.Conn.put_req_header(conn, name, value) end
    )
    |> @controller.receive(params)
  end

  @doc "Works every message that waits, as the job does."
  @spec worked(World.t()) :: World.t()
  def worked(world) do
    for event <- events(world), event.status == :pending do
      Ash.update(event, %{}, action: :process, authorize?: false)
    end

    world
  end

  @doc "The messages kept for the current store, the first one first."
  @spec events(World.t()) :: [struct()]
  def events(world) do
    id = site_id(world)

    InboxEvent
    |> Ash.read!(authorize?: false)
    |> Enum.filter(&(&1.site_id == id))
    |> Enum.sort_by(& &1.id)
  end

  @doc "The payments of the current store."
  @spec payments(World.t()) :: [Payment.t()]
  def payments(world), do: Ash.read!(Payment, tenant: site_id(world), authorize?: false)

  @doc "The payment `id` is in the current store, once, with this amount."
  @spec assert_paid(World.t(), String.t(), integer()) :: World.t()
  def assert_paid(world, id, minor) do
    assert [payment] = Enum.filter(payments(world), &(&1.provider_id == id))
    assert payment.status == :paid
    assert minor(MishkaCommerce.Pay.amount(payment)) == minor
    world
  end

  @doc "The provider answered the last message with `status`."
  @spec assert_answered(World.t(), pos_integer()) :: World.t()
  def assert_answered(%World{last: last} = world, status) do
    assert last == {:ok, status}
    world
  end
end
