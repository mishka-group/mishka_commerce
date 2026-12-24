# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Sending do
  @moduledoc """
  Calls the address of a webhook, once. What a call looks like:

      POST /hooks/commerce
      Content-Type: application/json
      X-Mishka-Event: order.paid
      X-Mishka-Delivery: 0199…        the id of the call, the same in each try
      X-Mishka-Try: 1 of 5
      X-Mishka-Signature: t=1767225600,v1=…

  ## The signature

  `t` is the second the call was signed at, and `v1` the HMAC SHA-256 of `t`, a point and the body as it came, with the secret of the
  webhook, in hex. The time is in what is signed, so nobody who once saw a call can send it again as a new one: **refuse one whose `t`
  is older than five minutes**. For a day after the secret was renewed there are two `v1`, the new one first, and one that fits is
  enough.

  ## Never into the server's own network

  The address is a person's word, so it goes through `MishkaCmsCore.Runtime.SafeFetch`: `https` alone, and no host that has any
  address of a private, local or reserved network. That is asked at each try, and the connection is made to the address
  that was checked and never looked up again, so a name that points elsewhere since it was saved, or between the check and the call,
  reaches nothing. **No redirect is followed**: a 3xx is a call that failed, whatever it points to.

  A try takes ten seconds at most, all told. Of the answer only its number is read.

  ## In a test

  `config :mishka_commerce, MishkaCommerce.Extend.Sending, req_options: [plug: …], resolver: {Module, :function}` answers the
  calls and the names.

  ## Telemetry

    * `[:mishka_cms, :commerce_hooks, :deliver, :start | :stop]` - a span around a try: `%{site_id:, event:}`, and on `:stop` its
      `failure:` (nil when it arrived) and `status:`. The address is in neither.

  The limit of time is of the whole call: an address that sends a letter now and then would never run into Req's own.
  """

  alias MishkaCmsCore.Runtime.SafeFetch
  alias MishkaCommerce.Extend.{Body, Webhook, WebhookDelivery}
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.PluginRun

  @limit 10_000
  @span [:mishka_cms, :commerce_hooks, :deliver]

  @typedoc "What became of a try, as the row keeps it."
  @type outcome :: %{
          required(:failure) => atom() | nil,
          optional(:status_code) => integer() | nil,
          optional(:took_ms) => non_neg_integer()
        }

  @doc "How many seconds a try may take."
  @spec seconds() :: pos_integer()
  def seconds, do: div(@limit, 1000)

  @doc "Whether a webhook may have this address: nothing is sent, only its name is looked up."
  @spec address(String.t()) :: :ok | {:error, String.t()}
  def address(url) do
    with {:ok, _target} <- target(url), do: :ok
  end

  @doc "The signature of `body` at the second `at` with each of `secrets`, as the header has it."
  @spec signature(String.t(), [String.t()], integer()) :: String.t()
  def signature(body, secrets, at) do
    signed =
      for secret <- secrets do
        mac = :crypto.mac(:hmac, :sha256, secret, "#{at}.#{body}")
        "v1=" <> Base.encode16(mac, case: :lower)
      end

    Enum.join(["t=#{at}" | signed], ",")
  end

  @doc "Sends `delivery` to `webhook`, as the try `nth` says it is."
  @spec try(WebhookDelivery.t(), Webhook.t(), String.t()) :: outcome()
  def try(%{site_id: site_id, event: event} = delivery, webhook, nth) do
    names = %{site_id: site_id, event: event}

    :telemetry.span(@span, names, fn ->
      outcome = called(delivery, webhook, nth)
      status = outcome[:status_code]
      {outcome, Map.merge(names, %{failure: outcome.failure, status: status})}
    end)
  end

  defp called(delivery, webhook, nth) do
    with {:ok, secret} <- Secret.open(webhook.secret, Secret.place(webhook, :secret)),
         {:ok, target} <- target(webhook.secret_url) do
      body = delivery |> Body.of() |> Jason.encode!()

      headers = [
        {"content-type", "application/json"},
        {"x-mishka-event", delivery.event},
        {"x-mishka-delivery", delivery.id},
        {"x-mishka-try", nth},
        {"x-mishka-signature", signature(body, [secret | still_good(webhook)], now())}
      ]

      post(target, body, headers)
    else
      {:error, _refused_address} -> %{failure: :address, status_code: nil}
      _no_secret -> %{failure: :unreadable, status_code: nil}
    end
  end

  defp now, do: DateTime.to_unix(DateTime.utc_now())

  defp still_good(%{old_secret: sealed, old_secret_until: %DateTime{} = until} = webhook) do
    with :lt <- DateTime.compare(DateTime.utc_now(), until),
         {:ok, secret} <- Secret.open(sealed, Secret.place(webhook, :old_secret)) do
      [secret]
    else
      _over_or_unreadable -> []
    end
  end

  defp still_good(_first_secret), do: []

  defp target(url) do
    case options()[:resolver] do
      nil -> SafeFetch.check(url)
      {module, function} -> SafeFetch.check(url, resolver: &apply(module, function, [&1]))
    end
  end

  defp post(target, body, headers) do
    options =
      Keyword.merge(
        [
          method: :post,
          body: body,
          headers: headers,
          redirect: false,
          retry: false,
          decode_body: false,
          compressed: false,
          receive_timeout: @limit,
          connect_options: [timeout: @limit],
          into: fn {:data, _words}, answer -> {:halt, answer} end
        ],
        options()[:req_options] || []
      )

    started = System.monotonic_time(:millisecond)

    task =
      Task.Supervisor.async_nolink(PluginRun.supervisor(), SafeFetch, :request, [target, options])

    answer = Task.yield(task, @limit) || Task.shutdown(task, :brutal_kill)
    Map.put(read(answer), :took_ms, System.monotonic_time(:millisecond) - started)
  end

  defp read({:ok, {:ok, %{status: status}}}) when status in 200..299,
    do: %{failure: nil, status_code: status}

  defp read({:ok, {:ok, %{status: status}}}) when status in 300..399,
    do: %{failure: :redirect, status_code: status}

  defp read({:ok, {:ok, %{status: status}}}), do: %{failure: :answer, status_code: status}

  defp read({:ok, {:error, %{reason: :timeout}}}), do: %{failure: :no_answer, status_code: nil}
  defp read(nil), do: %{failure: :no_answer, status_code: nil}
  defp read(_no_connection), do: %{failure: :no_way, status_code: nil}

  defp options, do: Application.get_env(:mishka_commerce, __MODULE__, [])
end
