# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.CartController do
  @moduledoc """
  The presses of the cart for a browser with no script, and the way back from the page of a provider. It draws nothing: each answers with the page of
  the site to go on to. A press asks the same door as the blocks (`MishkaCommerce.Carts`), and what it says goes along as a message.

  | Address | |
  |---|---|
  | `POST /commerce/cart/add` | puts `quantity` of `variant_id` in, then the cart |
  | `POST /commerce/checkout/pay` | pays by `way`, then the page of the provider, the thanks, or the checkout with what lacks |
  | `GET /commerce/checkout/return` | the buyer is back from the provider: the thanks, or the checkout |
  | `GET /commerce/checkout/cancel` | the buyer turned back: what was held is let go, then the checkout |
  | `GET /commerce/cart/back/:key` | the link of a reminder: the cart as it was left (`MishkaCommerce.Carts.Back`) |

  Those of the checkout change nothing a stranger could use: they look at the cart of this very browser and at nothing in the address but its language.
  """

  use Phoenix.Controller, formats: []

  import Plug.Conn

  alias MishkaCommerce.Carts
  alias MishkaCommerce.Carts.{Back, Paying, Who, Words}
  alias MishkaCommerce.Mail
  alias MishkaCommerce.Mail.Hooks.Page.Headers
  alias MishkaCommerce.Storefront.Address

  @doc "Puts something in the cart."
  @spec add(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def add(conn, typed) do
    asked(conn, typed, fn who ->
      %{said: said, tone: tone} = Carts.add(who, typed)
      conn |> told(said, tone) |> to_page(who, "commerce:cart")
    end)
  end

  @doc "Pays the cart."
  @spec pay(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def pay(conn, typed) do
    asked(conn, typed, fn who ->
      case Paying.pay(who, typed) do
        {:leave, url} ->
          conn |> seen_by_nobody() |> redirect(external: url)

        {:go, address} ->
          conn |> seen_by_nobody() |> redirect(to: address)

        {:stay, shown} ->
          conn |> told(shown.said, shown.tone) |> to_page(who, "commerce:checkout")
      end
    end)
  end

  @doc "Goes on with a buyer who is back from the page of the provider."
  @spec back(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def back(conn, params),
    do: asked(conn, params, &(conn |> seen_by_nobody() |> redirect(to: Paying.back(&1))))

  @doc "Goes on with a buyer who turned back there."
  @spec left(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def left(conn, params),
    do: asked(conn, params, &(conn |> seen_by_nobody() |> redirect(to: Paying.left(&1))))

  @doc "Brings a left cart back to who followed its link."
  @spec return(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def return(conn, %{"key" => key} = params) do
    asked(conn, params, fn who ->
      case Back.open(key, who) do
        :ok -> to_page(conn, who, "commerce:cart")
        :gone -> conn |> told(Words.said(:cart_gone), :bad) |> to_page(who, "commerce:cart")
        :too_many -> conn |> told(Words.said(:too_fast), :bad) |> to_page(who, "commerce:cart")
      end
    end)
  end

  defp asked(conn, params, fun) do
    language = Enum.find([params["language"], params["l"]], &is_binary/1)

    case Who.of_conn(conn, language) do
      nil ->
        conn |> seen_by_nobody() |> redirect(to: "/")

      %{site_id: site_id, visitor: visitor} = who ->
        Mail.Words.speaking(visitor.language, site_id, fn -> fun.(who) end)
    end
  end

  defp to_page(conn, who, record) do
    address = Address.page(who.visitor, record) || Address.page(who.visitor, "commerce:shop")
    conn |> seen_by_nobody() |> redirect(to: address || "/")
  end

  defp seen_by_nobody(conn), do: conn |> Headers.private() |> put_status(303)

  defp told(conn, nil, _tone), do: conn
  defp told(conn, said, :bad), do: put_flash(conn, :error, said)
  defp told(conn, said, _tone), do: put_flash(conn, :info, said)
end
