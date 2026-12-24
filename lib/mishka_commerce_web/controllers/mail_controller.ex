# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.MailController do
  @moduledoc """
  What a press on a page behind a link of an email does, and where the links of emails sent before lead. It draws nothing: the pages are
  the site's own (`MishkaCommerce.Mail.LinkPages`).

  | Address | `GET` | `POST` |
  |---|---|---|
  | `/commerce/emails/order/:token` | to the page of the order | |
  | `/commerce/emails/pay/:token` | to the page where it is paid | to the page of the provider, by `way` |
  | `/commerce/emails/return/:token` | | asks to send something of the order back |
  | `/commerce/emails/stop/:token` | to the page that asks | stops every email that is not about an order, or lets them come `again` |
  | `/commerce/back-in-stock/confirm/:token` | to the page that asks | says yes to being told |

  Opening one changes nothing, since mail programs and their scanners open every link. The `POST` of the stop page is also the "one click" of
  RFC 8058, which a mail program sends by itself: it is answered with an empty page, and any other with the page of the site.

  While the site does not show the page, each leads to the shop. `l` is the language of the email.
  """

  use Phoenix.Controller, formats: []

  import Plug.Conn

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Mail.{BehindLink, LinkPages}
  alias MishkaCommerce.Mail.Hooks.Page.Headers
  alias MishkaCommerce.Returns
  alias MishkaCommerce.Returns.Offer
  alias MishkaCommerce.Storefront.Address
  alias MishkaCommerceWeb.Shared.StoreHost

  @doc "Leads to the page of `conn.private.commerce_link`, in the language of the email."
  @spec open(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def open(conn, %{"token" => key} = params) do
    kind = conn.private.commerce_link
    to_page(conn, 302, kind, key, params["l"] || written_in(kind, key, tenant(conn)), nil)
  end

  @doc "Opens the page of the provider."
  @spec go_to_pay(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def go_to_pay(conn, %{"token" => key} = params) do
    with {:ok, letter, order} <- BehindLink.order(key, tenant(conn)),
         {:ok, url} <- BehindLink.pay(letter, order, params["way"]) do
      conn |> Headers.private() |> put_status(303) |> redirect(external: url)
    else
      :error -> to_page(conn, 303, :pay, key, params["l"], "failed")
    end
  end

  @doc "Asks to send pieces of the order back, by the rules of the store (`MishkaCommerce.Returns.ask/2`)."
  @spec asks_back(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def asks_back(conn, %{"token" => key} = params) do
    done =
      with {:ok, _letter, order} <- BehindLink.order(key, tenant(conn)),
           {:ok, given} <- Offer.asked(params),
           {:ok, _return} <- Returns.ask(order, given) do
        "asked"
      else
        _refused -> "refused"
      end

    to_page(conn, 303, :order, key, params["l"], done)
  end

  @doc "Stops the emails, or lets them come again with `again`."
  @spec stopped(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def stopped(conn, %{"token" => key, "again" => "yes"} = params) do
    MishkaCommerce.allow_emails(key, tenant: tenant(conn))
    to_page(conn, 303, :stop, key, params["l"], "again")
  end

  def stopped(conn, %{"token" => key} = params) do
    MishkaCommerce.stop_emails(key, tenant: tenant(conn))

    if params["List-Unsubscribe"] == "One-Click",
      do: conn |> Headers.private() |> send_resp(200, ""),
      else: to_page(conn, 303, :stop, key, params["l"], "stopped")
  end

  @doc "Says yes to being told."
  @spec confirmed(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def confirmed(conn, %{"token" => key} = params) do
    MishkaCommerce.confirm_telling_me(key, tenant: tenant(conn))
    to_page(conn, 303, :confirm, key, params["l"], "yes")
  end

  defp tenant(conn), do: StoreHost.asked(conn)

  defp written_in(kind, key, site_id) when kind in [:order, :pay] do
    case BehindLink.order(key, site_id) do
      {:ok, %{language: language}, _order} -> language
      :error -> nil
    end
  end

  defp written_in(_kind, _key, _site_id), do: nil

  defp to_page(conn, status, kind, key, language, done) do
    site_id = tenant(conn)

    address =
      case LinkPages.address(kind, key, language, site_id) do
        nil ->
          Address.plain(site_id, "commerce:shop", language || Languages.primary(site_id), %{}) ||
            "/"

        page ->
          Address.with_params(page, if(done, do: %{"done" => done}, else: %{}))
      end

    conn |> Headers.private() |> put_status(status) |> redirect(to: address)
  end
end
