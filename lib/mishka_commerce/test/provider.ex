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

    * `down: true` - it does not answer; `:lost` - it does the work, and the answer never comes; `{true, "refunds"}` or
      `{:lost, "refunds"}` - the same for a `POST` to that path alone, while it can still be read;
    * `says: {"refunds", 402}` - it refuses a `POST` to that path with this status;
    * `closes: false` - it cannot end a page, as PayPal, so a buyer can still pay it;
    * `during: fun` - runs once, with the page's id, while the store still waits for the answer to its opening. A
      race is one line then, and the same each time;
    * `at: {"refunds", fun}` - runs `fun` in each asker of a `POST` to that path, before the work is done. A test that lets
      nobody on until all of them are there has them at the same point, every time.

  The same request twice is done once, at the same moment too, and no answer tells the asker not to try again at once, so
  a test never waits. Ids grow, as at a provider.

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
          refunds: [],
          places: %{},
          answered: %{},
          down: false,
          says: nil,
          closes: true,
          during: nil,
          at: nil,
          over: 0
        }
      end)

    PayTest.stub_http(&answer(&1, provider))
    provider
  end

  @doc "What it knows: its `pages`, its `payments` and its `places`, each by its id, and its `refunds`."
  @spec now(pid()) :: map()
  def now(provider), do: Agent.get(provider, & &1)

  @doc "Changes how it behaves."
  @spec set(pid(), keyword()) :: :ok
  def set(provider, more), do: Agent.update(provider, &Map.merge(&1, Map.new(more)))

  @doc "Changes one of its `:pages`, `:payments` or `:places` (where it collects tax)."
  @spec put(pid(), :pages | :payments | :places, String.t(), map()) :: :ok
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

  defp new_id(prefix) do
    number = [:positive, :monotonic] |> System.unique_integer() |> Integer.to_string()
    "#{prefix}_#{String.pad_leading(number, 20, "0")}"
  end

  defp answer(conn, provider) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)
    ["Bearer sk_" <> key] = Plug.Conn.get_req_header(conn, "authorization")
    set = if String.starts_with?(key, "live"), do: :live, else: :test

    params =
      conn.query_string
      |> URI.decode_query()
      |> then(&URI.decode_query(body, &1))
      |> Map.put(:set, set)

    now = now(provider)
    arrived(now.at, conn)
    down = down(now.down, conn)
    once = conn |> Plug.Conn.get_req_header("idempotency-key") |> List.first()

    reply =
      case {down, refuses(now.says, conn)} do
        {true, _any} -> nil
        {_answers, nil} -> once(once, conn, params, provider)
        {_answers, refusal} -> refusal
      end

    case {down, reply} do
      {false, {status, said}} -> conn |> Plug.Conn.put_status(status) |> Req.Test.json(said)
      _no_answer -> no_answer(conn)
    end
  end

  defp arrived({path, fun}, %{method: "POST", path_info: asked}),
    do: if(path in asked, do: fun.())

  defp arrived(_nothing, _conn), do: nil

  defp down({how, path}, %{method: "POST", path_info: asked}), do: path in asked and how
  defp down({_how, _path}, _reading), do: false
  defp down(how, _conn), do: how

  defp refuses({path, status}, %{method: "POST", path_info: asked}) do
    if path in asked,
      do: {status, %{"error" => %{"type" => "invalid_request_error", "message" => "refused"}}}
  end

  defp refuses(_nothing, _conn), do: nil

  defp no_answer(conn) do
    conn
    |> Plug.Conn.put_resp_header("stripe-should-retry", "false")
    |> Plug.Conn.put_status(503)
    |> Req.Test.json(%{"error" => %{"type" => "api_error", "message" => "down"}})
  end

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
    refund = %{
      "object" => "refund",
      "id" => new_id("re"),
      "status" => "succeeded",
      "payment_intent" => id,
      "amount" => String.to_integer(params["amount"]),
      "currency" => "usd",
      "metadata" => %{"mishka_pay_reference" => params["metadata[mishka_pay_reference]"]},
      "created" => System.system_time(:second)
    }

    case Agent.get_and_update(provider, &given_back(&1, refund)) do
      :ok -> {200, refund}
      :over -> {400, %{"error" => %{"type" => "invalid_request_error", "message" => "too much"}}}
    end
  end

  defp reply("GET", ["v1", "refunds"], params, provider) do
    of =
      for %{"payment_intent" => id} = refund <- now(provider).refunds,
          id == params["payment_intent"],
          do: refund

    {200, %{"object" => "list", "data" => of, "has_more" => false}}
  end

  defp reply("GET", ["v1", "tax", "registrations"], _params, provider) do
    {200, %{"object" => "list", "data" => Map.values(now(provider).places), "has_more" => false}}
  end

  defp reply("POST", ["v1", "tax", "registrations"], %{"country" => country} = params, provider) do
    low = String.downcase(country)

    options = %{
      "type" => params["country_options[#{low}][type]"],
      "state" => params["country_options[#{low}][state]"]
    }

    id = new_id("taxreg")

    place = %{
      "id" => id,
      "country" => country,
      "status" => "active",
      "country_options" => %{low => options}
    }

    during = Agent.get_and_update(provider, &{&1.during, %{&1 | during: nil}})
    put(provider, :places, id, place)
    if during, do: during.(id)
    {200, place}
  end

  defp reply("POST", ["v1", "tax", "registrations", id], _params, provider) do
    put(provider, :places, id, %{"status" => "expired"})
    {200, now(provider).places[id]}
  end

  defp reply(_method, _path, _params, _provider), do: {200, %{"object" => "list", "data" => []}}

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

  defp given_back(now, %{"payment_intent" => id, "amount" => minor} = refund) do
    payment = now.payments[id]
    back = (payment[:refunded] || 0) + minor

    if back > taken(payment) do
      {:over, %{now | over: now.over + 1}}
    else
      charge =
        Map.merge(payment["latest_charge"] || %{}, %{
          "object" => "charge",
          "id" => "ch_" <> id,
          "amount_refunded" => back
        })

      payment = Map.merge(payment, %{:refunded => back, "latest_charge" => charge})
      {:ok, %{put_in(now, [:payments, id], payment) | refunds: [refund | now.refunds]}}
    end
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
