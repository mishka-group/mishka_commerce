# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.WebhookController do
  @moduledoc """
  Takes what a payment provider tells a store: `POST /webhooks/commerce/:provider/:tenant`, the address One
  provider shows (`address/3`). The tenant is `MishkaCommerce.Pay.Tenant`, so a store's test keys and its live
  ones have an address each.

  Anybody may call it, so it trusts nothing but the signature, which `MishkaPay.Webhook` checks over the bytes
  as they came, with the webhook secret of that store and that set alone. It reads no session and starts none.

    * A body over 1 MB is refused with 413 before anything is done with it.
    * No keys, a wrong signature, an old one and a changed body all answer the same 400, so nobody can find out
      which stores there are.
    * A checked message is kept first and answered at once. The work is a job's
      (`MishkaCommerce.Pay.InboxEvent`).

  The path starts with `/webhooks`, since the CMS keeps the bytes of a body only there
  (`MishkaCmsCore.Runtime.Plugs.RawBody`). Every refused message is counted without its body
  (`MishkaCommerce.Pay.WebhookRejection`).
  """

  use Phoenix.Controller, formats: []

  import Plug.Conn

  alias MishkaCmsCore.Runtime.Plugs.RawBody
  alias MishkaCommerce.Pay.Hooks.WebhookAnswered
  alias MishkaPay.Webhook

  @at ["webhooks", "commerce"]
  @plug Webhook.init(at: Enum.join(["" | @at], "/"))
  @most 1_000_000

  @doc "The address a store gives `provider` for one set of keys, on `origin` (`https://shop.example`)."
  @spec address(String.t(), String.t(), String.t()) :: String.t()
  def address(origin, provider, tenant),
    do: Enum.join([origin | @at] ++ [provider, tenant], "/")

  @doc "Hands the message to mishka_pay, which checks it and answers."
  def receive(conn, %{"provider" => provider, "tenant" => tenant}) do
    case body(conn) do
      {:ok, body, conn} ->
        conn
        |> put_private(:mishka_pay_raw_body, body)
        |> Map.put(:path_info, @at ++ [provider, tenant])
        |> Webhook.call(@plug)

      {:too_large, conn} ->
        too_large(conn, provider)
    end
  end

  defp body(conn) do
    case RawBody.raw_body(conn) do
      body when is_binary(body) and byte_size(body) > @most -> {:too_large, conn}
      body when is_binary(body) and body != "" -> {:ok, body, conn}
      _nothing_kept -> read(conn)
    end
  end

  # A body of a type the CMS reads no fields from is still in the connection.
  defp read(conn) do
    case read_body(conn, length: @most) do
      {:ok, body, conn} -> {:ok, body, conn}
      {:more, _part, conn} -> {:too_large, conn}
      {:error, _reason} -> {:ok, "", conn}
    end
  end

  # Counted with no store: it was not checked, so the name in its address proves nothing.
  defp too_large(conn, provider) do
    sent = conn |> send_resp(413, "") |> halt()

    with {:ok, _provider} <- MishkaPay.Provider.capable(provider, :webhook) do
      WebhookAnswered.call(%{
        event: nil,
        provider: provider,
        tenant: nil,
        status: 413,
        outcome: :too_large
      })
    end

    sent
  end
end
