# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Provider do
  @moduledoc """
  A payment provider that remembers, for a test about what happens over time: the pages a store opened, who paid them,
  what was taken and given back. It speaks as Stripe does and never leaves the machine.

      provider = Provider.start()
      {:ok, %{checkout: checkout}} = Pay.checkout(site_id(world), asked)
      payment = Provider.pay(provider, checkout.checkout_id)
      Provider.tell(world, provider, payment)

  `set/2` changes how it behaves:

    * `down: true` - it does not answer; `:lost` - it does the work, and the answer never comes;
    * `closes: false` - it cannot end a page, as PayPal, so a buyer can still pay it;
    * `during: fun` - runs once, with the page's id, while the store still waits for the answer to its opening. A
      race is one line then, and the same each time.

  It gives back no more than it took, and counts in `over` how often it was asked to.

  `MishkaCommerce.Test.Pay` is the simpler one, for a test about one call.
  """

  import MishkaCommerce.Test.Pay, only: [message: 4, worked: 1]

  alias MishkaPay.Test, as: PayTest

  @doc "Starts one, and gives every call of the test to it."
  @spec start() :: pid()
  def start do
    {:ok, provider} =
      Agent.start_link(fn ->
        %{
          pages: %{},
          payments: %{},
          answered: %{},
          down: false,
          closes: true,
          during: nil,
          over: 0
        }
      end)

    PayTest.stub_http(&answer(&1, provider))
    provider
  end

  @doc "What it knows: its `pages` and its `payments`, each by its id."
  @spec now(pid()) :: map()
  def now(provider), do: Agent.get(provider, & &1)

  @doc "Changes how it behaves."
  @spec set(pid(), keyword()) :: :ok
  def set(provider, more), do: Agent.update(provider, &Map.merge(&1, Map.new(more)))

  @doc "Changes one of its `:pages` or `:payments`."
  @spec put(pid(), :pages | :payments, String.t(), map()) :: :ok
  def put(provider, kind, id, more) do
    Agent.update(
      provider,
      &update_in(&1, [kind, id], fn had -> Map.merge(had || %{}, more) end)
    )
  end

  @doc "A buyer pays the page, when it can be paid. Answers the id of the payment, or nil."
  @spec pay(pid(), String.t(), map()) :: String.t() | nil
  def pay(provider, page_id, more \\ %{}) do
    case now(provider).pages[page_id] do
      %{status: "open"} = page ->
        payment = new_id("pi")

        said = %{
          "id" => payment,
          "amount" => page.amount,
          "metadata" => %{"mishka_pay_reference" => page.reference},
          "status" => if(page.hold, do: "requires_capture", else: "succeeded"),
          "created" => System.system_time(:second),
          set: page.set
        }

        put(provider, :payments, payment, Map.merge(said, more))
        put(provider, :pages, page_id, %{status: "complete", payment: payment})
        payment

      _cannot_be_paid ->
        nil
    end
  end

  @doc "Sends the current store the message about the payment, at the address of its keys, and works it."
  @spec tell(MishkaCommerce.Test.World.t(), pid(), String.t()) :: MishkaCommerce.Test.World.t()
  def tell(world, provider, payment) do
    set = now(provider).payments[payment].set
    world |> message("payment_intent.succeeded", payment, set: set) |> worked()
  end

  # Later ids are greater, as at a provider.
  defp new_id(prefix) do
    number = [:positive, :monotonic] |> System.unique_integer() |> Integer.to_string()
    "#{prefix}_#{String.pad_leading(number, 20, "0")}"
  end

  defp answer(conn, provider) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)
    ["Bearer sk_" <> key] = Plug.Conn.get_req_header(conn, "authorization")
    set = if String.starts_with?(key, "live"), do: :live, else: :test
    params = body |> URI.decode_query() |> Map.put(:set, set)
    %{down: down} = now(provider)
    once = conn |> Plug.Conn.get_req_header("idempotency-key") |> List.first()
    reply = if down != true, do: once(once, conn, params, provider)

    case {down, reply} do
      {false, {status, said}} -> conn |> Plug.Conn.put_status(status) |> Req.Test.json(said)
      _no_answer -> down(conn)
    end
  end

  # It says itself not to try again, so a test never waits.
  defp down(conn) do
    conn
    |> Plug.Conn.put_resp_header("stripe-should-retry", "false")
    |> Plug.Conn.put_status(503)
    |> Req.Test.json(%{"error" => %{"type" => "api_error", "message" => "down"}})
  end

  # The same request twice is done once, at the same moment too.
  defp once(nil, conn, params, provider), do: reply(conn.method, conn.path_info, params, provider)

  defp once(key, conn, params, provider) do
    :global.trans({{provider, key}, self()}, fn ->
      with nil <- now(provider).answered[key] do
        reply = reply(conn.method, conn.path_info, params, provider)
        Agent.update(provider, &put_in(&1, [:answered, key], reply))
        reply
      end
    end)
  end

  defp reply("POST", ["v1", "checkout", "sessions"], params, provider) do
    id = new_id("cs")

    put(provider, :pages, id, %{
      reference: params["client_reference_id"],
      amount: String.to_integer(params["line_items[0][price_data][unit_amount]"]),
      status: "open",
      payment: nil,
      set: params.set,
      hold: params["payment_intent_data[capture_method]"] == "manual"
    })

    opened = page(id, now(provider))
    during = Agent.get_and_update(provider, &{&1.during, %{&1 | during: nil}})
    if during, do: during.(id)
    {200, opened}
  end

  defp reply("GET", ["v1", "checkout", "sessions", id], _params, provider),
    do: {200, page(id, now(provider))}

  defp reply("POST", ["v1", "checkout", "sessions", id, "expire"], _params, provider) do
    case {now(provider).closes, now(provider).pages[id]} do
      {true, %{status: "open"}} ->
        put(provider, :pages, id, %{status: "expired"})
        {200, page(id, now(provider))}

      _not_open ->
        {400, %{"error" => %{"type" => "invalid_request_error", "message" => "not open"}}}
    end
  end

  defp reply("GET", ["v1", "payment_intents", id], _params, provider),
    do: {200, payment(id, now(provider))}

  defp reply("POST", ["v1", "payment_intents", id, "cancel"], _params, provider),
    do: held(provider, id, "canceled")

  defp reply("POST", ["v1", "payment_intents", id, "capture"], _params, provider),
    do: held(provider, id, "succeeded")

  defp reply("POST", ["v1", "refunds"], %{"payment_intent" => id} = params, provider) do
    minor = String.to_integer(params["amount"])
    payment = now(provider).payments[id]
    had = payment[:refunded] || 0

    if had + minor > taken(payment) do
      Agent.update(provider, &%{&1 | over: &1.over + 1})
      {400, %{"error" => %{"type" => "invalid_request_error", "message" => "too much"}}}
    else
      given_back(provider, id, had, minor)
    end
  end

  defp reply(_method, _path, _params, _provider), do: {200, %{"object" => "list", "data" => []}}

  # Held money is taken or let go once, whoever is first.
  defp held(provider, id, status) do
    done =
      Agent.get_and_update(provider, fn now ->
        case now.payments[id]["status"] do
          "requires_capture" -> {:ok, put_in(now, [:payments, id, "status"], status)}
          _over -> {:over, now}
        end
      end)

    case done do
      :ok ->
        {200, payment(id, now(provider))}

      :over ->
        {400, %{"error" => %{"type" => "invalid_request_error", "message" => "not held"}}}
    end
  end

  @doc "What it took of a payment it knows, in the smallest unit."
  @spec taken(map()) :: non_neg_integer()
  def taken(%{"status" => "succeeded"} = payment),
    do: payment["amount_received"] || payment["amount"]

  def taken(_not_taken), do: 0

  defp given_back(provider, id, had, minor) do
    charge =
      Map.merge(now(provider).payments[id]["latest_charge"] || %{}, %{
        "object" => "charge",
        "id" => "ch_" <> id,
        "amount_refunded" => had + minor
      })

    put(provider, :payments, id, %{:refunded => had + minor, "latest_charge" => charge})

    {200,
     %{
       "object" => "refund",
       "id" => new_id("re"),
       "status" => "succeeded",
       "payment_intent" => id,
       "amount" => minor,
       "currency" => "usd",
       "created" => System.system_time(:second)
     }}
  end

  defp payment(id, %{payments: payments}),
    do: PayTest.stripe_object(:payment_intent, Map.drop(payments[id], [:set, :refunded]))

  defp page(id, %{pages: pages}) do
    page = pages[id]

    said = %{
      "object" => "checkout.session",
      "id" => id,
      "mode" => "payment",
      "status" => page.status,
      "client_reference_id" => page.reference,
      "payment_intent" => page.payment,
      "currency" => "usd"
    }

    case page.status do
      "open" -> Map.put(said, "url", "https://pay.test/#{id}")
      _over -> said
    end
  end
end
