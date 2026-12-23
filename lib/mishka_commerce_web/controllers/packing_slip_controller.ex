# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.PackingSlipController do
  @moduledoc """
  The packing slips of one or more orders, `/admin/dashboard/commerce/orders/slips?ids=...`: one page of paper for each, for who packs.
  A slip has the number, the address, how it is sent, and each item with its quantity and its SKU. It has no price, as the parcel may
  be a present.

  It is a page to print, with a button for it that is not on the paper. The orders are read as the person signed in, so an order of
  another store is not there. Nobody's order, or none that may be read, is the 404 of a missing page.
  """

  use Phoenix.Controller, formats: [:html]
  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Helpers.{Shapes, TimeZones}
  alias MishkaCommerceWeb.Parts.Orders.{OrderMoves, OrderWords}
  alias MishkaCommerceWeb.Shared.StoreName
  alias MishkaCommerceWeb.SidebarMenu
  alias Phoenix.HTML.Safe

  @most 100

  @doc "The address of the slips of the orders `ids`."
  @spec path([String.t()]) :: String.t()
  def path(ids),
    do:
      "/admin/dashboard/commerce/orders/slips?" <>
        URI.encode_query(%{"ids" => Enum.join(ids, ",")})

  @doc false
  def show(%{assigns: %{current_user: %{id: _id} = user}} = conn, %{"ids" => ids})
      when is_binary(ids) do
    with true <- may?(user), [_first | _more] = orders <- orders(ids, user) do
      assigns = %{
        __changed__: nil,
        slips: Enum.map(orders, &slip/1),
        nonce: conn.assigns[:csp_nonce],
        language: Gettext.get_locale(MishkaCmsCore.Gettext)
      }

      page = assigns |> sheet() |> Safe.to_iodata()
      conn |> put_resp_content_type("text/html") |> send_resp(200, page)
    else
      _none -> missing()
    end
  end

  def show(_conn, _params), do: missing()

  defp may?(user),
    do:
      AccessPermissions.match?(user, %{}, permissions: SidebarMenu.permissions("commerce.orders"))

  defp orders(ids, user) do
    ids =
      for id <- ids |> String.split(",", trim: true) |> Enum.take(@most),
          {:ok, id} <- [Ecto.UUID.cast(id)],
          do: id

    orders = ids |> OrderMoves.read(user) |> Map.new(&{&1.id, &1})
    for id <- ids, order = orders[id], do: order
  end

  defp missing, do: raise(NotFoundError, message: "File not found")

  defp slip(%{site_id: site_id} = order) do
    lines = order.lines |> Enum.filter(& &1.delivered) |> Enum.sort_by(& &1.position)

    %{
      store: StoreName.of(site_id),
      number: order.number,
      test: order.test,
      day: order.placed_at |> DateTime.shift_zone!(TimeZones.of(site_id)) |> Localized.date(),
      to: address(order),
      sent: OrderWords.sent(order),
      lines: lines,
      units: OrderWords.items(Enum.sum_by(lines, & &1.quantity))
    }
  end

  defp address(%{ship_to: nil} = order), do: [OrderWords.buyer(order)]

  defp address(%{ship_to: place} = order) do
    [
      Shapes.at(place, :name) || OrderWords.buyer(order),
      Shapes.at(place, :company),
      Shapes.at(place, :line1),
      Shapes.at(place, :line2),
      Enum.join(Enum.filter([Shapes.at(place, :postcode), Shapes.at(place, :city)], & &1), " "),
      Shapes.at(place, :region),
      OrderWords.country(Shapes.at(place, :country))
    ]
    |> Enum.reject(&(&1 in [nil, ""]))
  end

  defp sheet(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang={@language} dir={Languages.direction(@language)}>
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{gettext("Packing slips")}</title>
        <style nonce={@nonce}>
          body { font: 14px/1.45 system-ui, sans-serif; color: #17161a; margin: 0; background: #f2f1ec; }
          nav { position: sticky; top: 0; display: flex; gap: 12px; align-items: center; padding: 12px 20px; background: #fff; border-bottom: 1px solid #ecebe6; }
          nav button { font: inherit; font-weight: 700; padding: 10px 18px; border-radius: 10px; border: 0; background: #17161a; color: #fff; cursor: pointer; }
          article { background: #fff; max-width: 720px; margin: 20px auto; padding: 36px 40px; box-sizing: border-box; break-after: page; }
          article:last-of-type { break-after: auto; }
          header { display: flex; justify-content: space-between; gap: 20px; }
          h1 { font-size: 22px; margin: 0; } h2 { font-size: 12px; margin: 0 0 4px; color: #5c5a54; }
          address { font-style: normal; } section { margin-top: 24px; display: flex; gap: 40px; flex-wrap: wrap; }
          table { width: 100%; border-collapse: collapse; margin-top: 24px; } th { text-align: start; font-size: 12px; color: #5c5a54; }
          td, th { padding: 9px 8px 9px 0; border-bottom: 1px solid #d9d7d0; vertical-align: top; } .n { width: 60px; font-weight: 700; } .t { width: 36px; }
          .t span { display: inline-block; width: 16px; height: 16px; border: 1.5px solid #17161a; border-radius: 3px; }
          small { color: #5c5a54; } .test { font-weight: 700; border: 2px solid #8a5a00; color: #8a5a00; padding: 2px 8px; }
          @media print { nav { display: none; } body { background: #fff; } article { margin: 0; padding: 0; max-width: none; } }
        </style>
      </head>
      <body>
        <nav>
          <button type="button" id="print">{gettext("Print")}</button>
          <span>{gettext("One page for each order. There is no price on it.")}</span>
        </nav>
        <article :for={slip <- @slips} data-testid="commerce-slip">
          <header>
            <div>
              <h1>{slip.number}</h1>
              <small>{gettext("Ordered on {$day}", day: slip.day)}</small>
            </div>
            <div><strong>{slip.store}</strong></div>
          </header>
          <p :if={slip.test}><span class="test">{gettext("A test order. Do not send it.")}</span></p>
          <section>
            <div>
              <h2>{gettext("Goes to")}</h2>
              <address>
                <div :for={line <- slip.to}><bdi>{line}</bdi></div>
              </address>
            </div>
            <div>
              <h2>{gettext("How it is sent")}</h2>
              <bdi>{slip.sent}</bdi>
            </div>
          </section>
          <table>
            <thead>
              <tr>
                <th class="t"></th>
                <th class="n">{gettext("Units")}</th>
                <th>{gettext("Item")}</th>
                <th>{gettext("SKU")}</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={line <- slip.lines}>
                <td class="t"><span></span></td>
                <td class="n">{line.quantity}</td>
                <td>
                  <bdi>{line.name}</bdi>
                  <div :if={line.variant_name not in [nil, ""]}>
                    <small><bdi>{line.variant_name}</bdi></small>
                  </div>
                </td>
                <td><bdi>{line.sku}</bdi></td>
              </tr>
            </tbody>
          </table>
          <p><strong>{slip.units}</strong></p>
        </article>
        <script nonce={@nonce}>
          document.getElementById("print").addEventListener("click", function () { window.print(); });
        </script>
      </body>
    </html>
    """
  end
end
