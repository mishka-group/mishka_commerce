# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.MailController do
  @moduledoc """
  The pages the links of an email open. None asks who somebody is: the key in the address is what the owner of the mailbox has.

  | Address | Shows | A press |
  |---|---|---|
  | `/commerce/emails/order/:key` | the order as it stands | |
  | `/commerce/emails/pay/:key` | what is owed, and the ways to pay it | goes to the page of the provider |
  | `/commerce/emails/stop/:key` | the question | stops every email that is not about an order |
  | `/commerce/back-in-stock/confirm/:key` | the question | says yes to being told |

  Opening one changes nothing, since mail programs and their scanners open every link: only a `POST` does. The one of the stop page is also
  the "one click" of RFC 8058, which a mail program sends by itself. A key nobody has reads the same as one that worked, so no page tells who is
  written to, but an order that is not there is a 404.

  `l` is the language of the email. The pages let a form end up on any `https:` address: a browser asks `form-action` about where a
  press leads in the end too, and the page of a provider is anywhere.
  """

  use Phoenix.Controller, formats: []

  import Plug.Conn

  alias MishkaCmsCore.Install.Extensions
  alias MishkaCommerce.Mail.{BehindLink, Links, Page, Words}
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerceWeb.Shared.StoreName

  @doc "An order as it stands."
  @spec order(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def order(conn, %{"key" => key}) do
    with_order(conn, key, fn letter, order ->
      owed? = BehindLink.ways(order) != []

      page(conn, letter.language, fn ->
        letter
        |> BehindLink.told(order)
        |> Map.merge(%{
          heading: Words.said(:your_order),
          text: BehindLink.where(order),
          link: owed? && %{label: Words.said(:pay_now), href: Links.pay(key, letter.site_id)}
        })
      end)
    end)
  end

  @doc "What is owed, with a button for each way to pay it."
  @spec pay(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def pay(conn, %{"key" => key}) do
    with_order(conn, key, &to_pay(conn, &1, &2, nil))
  end

  @doc "Opens the page of the provider."
  @spec go_to_pay(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def go_to_pay(conn, %{"key" => key} = params) do
    with_order(conn, key, fn letter, order ->
      case BehindLink.pay(letter, order, params["way"]) do
        {:ok, url} ->
          conn |> put_status(303) |> redirect(external: url)

        :error ->
          to_pay(conn, letter, order, :pay_page_down)
      end
    end)
  end

  defp to_pay(conn, %{key: key, site_id: site_id} = letter, order, failed) do
    ways = BehindLink.ways(order)
    action = Links.pay(key, site_id)

    page(conn, letter.language, fn ->
      buttons =
        for way <- ways, do: %{label: way.label, action: action, name: "way", value: way.key}

      letter
      |> BehindLink.told(order)
      |> Map.merge(%{
        heading: Words.said(if BehindLink.owed?(order), do: :pay_now, else: :your_order),
        text: pay_text(failed, order, ways),
        buttons: buttons
      })
    end)
  end

  defp pay_text(failed, _order, [_way | _more]) when failed != nil, do: Words.said(failed)
  defp pay_text(_first, _order, [_way | _more]), do: Words.said(:choose_way)

  defp pay_text(_first, order, []),
    do: if(!BehindLink.owed?(order), do: Words.said(:nothing_to_pay))

  @doc "Asks whether the emails stop."
  @spec stop(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def stop(conn, params) do
    asked(conn, params, fn ->
      %{
        heading: Words.said(:stop_them?),
        text: Words.said(:orders_still),
        buttons: [%{label: Words.said(:stop), action: here(conn)}]
      }
    end)
  end

  @doc "Stops them, or lets them come again with `again`."
  @spec stopped(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def stopped(conn, %{"key" => key} = params) do
    again? = params["again"] == "yes"
    act = if again?, do: &MishkaCommerce.allow_emails/2, else: &MishkaCommerce.stop_emails/2
    with "" <> site_id <- tenant(conn), do: act.(key, tenant: site_id)

    asked(conn, params, fn ->
      if again?,
        do: %{heading: Words.said(:come_again)},
        else: %{
          heading: Words.said(:stopped),
          text: Words.said(:orders_still),
          buttons: [
            %{
              label: Words.said(:send_again),
              action: here(conn),
              name: "again",
              value: "yes"
            }
          ]
        }
    end)
  end

  @doc "Asks whether the address wants to be told."
  @spec confirm(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def confirm(conn, params) do
    asked(conn, params, fn ->
      %{
        heading: Words.said(:your_address?),
        buttons: [%{label: Words.said(:yes), action: here(conn)}]
      }
    end)
  end

  @doc "Says yes."
  @spec confirmed(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def confirmed(conn, %{"key" => key} = params) do
    with "" <> site_id <- tenant(conn),
         do: MishkaCommerce.confirm_telling_me(key, tenant: site_id)

    asked(conn, params, fn ->
      %{heading: Words.said(:we_write)}
    end)
  end

  defp here(conn),
    do: conn.request_path <> if(conn.query_string == "", do: "", else: "?" <> conn.query_string)

  defp tenant(conn) do
    site_id = Ash.PlugHelpers.get_tenant(conn)
    if is_binary(site_id) and Extensions.active?(site_id, :mishka_commerce), do: site_id
  end

  defp with_order(conn, key, fun) do
    with "" <> site_id <- tenant(conn),
         {:ok, letter, order} <- BehindLink.order(key, site_id) do
      fun.(letter, order)
    else
      _none -> missing(conn)
    end
  end

  defp asked(conn, params, fun) do
    case tenant(conn) do
      nil -> missing(conn)
      site_id -> page(conn, language(params["l"], site_id), fun)
    end
  end

  defp language(asked, site_id) do
    [main | _others] = shown = ShopLanguages.shown(site_id)
    if asked in shown, do: asked, else: main
  end

  defp page(conn, language, fun), do: drawn(conn, 200, language, fun)

  # sobelow_skip ["XSS.SendResp"]
  defp drawn(conn, status, language, fun) do
    site_id = tenant(conn)
    nonce = 16 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)

    html =
      Words.speaking(language, site_id, fn ->
        fun.()
        |> Map.merge(%{store: StoreName.of(site_id), language: language, nonce: nonce})
        |> Page.render()
      end)

    conn |> private(nonce) |> put_resp_content_type("text/html") |> send_resp(status, html)
  end

  defp missing(conn) do
    case tenant(conn) do
      nil ->
        send_resp(conn, 404, "")

      site_id ->
        drawn(conn, 404, language(nil, site_id), fn ->
          %{heading: Words.said(:dead_link)}
        end)
    end
  end

  defp private(conn, nonce) do
    policy =
      "default-src 'none'; style-src 'nonce-#{nonce}'; form-action 'self' https:; base-uri 'none'; frame-ancestors 'none'"

    conn
    |> put_resp_header("content-security-policy", policy)
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("referrer-policy", "no-referrer")
    |> put_resp_header("x-robots-tag", "noindex, nofollow")
  end
end
