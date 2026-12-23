# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.PackingSlipController do
  @moduledoc """
  The packing slips of one or more orders, `/admin/dashboard/commerce/orders/slips?ids=...`: one page of paper for each, for who packs.
  A slip has the number, the address, how it is sent, and each item with its quantity and its SKU. It has no price, as the parcel may
  be a present. One of an order that must not go yet says so on the paper.

  Its route answers whatever a browser asks for (`accepts: :any`), so the page names its own format.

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
        slips: Enum.map(orders, &slip/1),
        nonce: conn.assigns[:csp_nonce],
        language: Gettext.get_locale(MishkaCmsCore.Gettext)
      }

      conn
      |> put_format("html")
      |> put_root_layout(false)
      |> put_layout(false)
      |> put_view(html: __MODULE__)
      |> render(:sheet, assigns)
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
      stop: stop(order),
      day: order.placed_at |> DateTime.shift_zone!(TimeZones.of(site_id)) |> Localized.date(),
      to: address(order),
      sent: OrderWords.sent(order),
      lines: lines,
      units: OrderWords.items(Enum.sum_by(lines, & &1.quantity))
    }
  end

  defp stop(%{test: true}), do: gettext("A test order. Do not send it.")
  defp stop(%{state: :ended}), do: gettext("Canceled. Do not send it.")
  defp stop(%{state: :on_hold}), do: gettext("On hold. Do not send it yet.")
  defp stop(%{stage: :placed}), do: gettext("Not paid yet. Do not send it yet.")
  defp stop(_goes_on), do: nil

  defp address(%{ship_to: place} = order) do
    lines = OrderWords.address(order)
    if Shapes.at(place, :name) in [nil, ""], do: [OrderWords.buyer(order) | lines], else: lines
  end

  @doc false
  def sheet(assigns) do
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
          ul { list-style: none; margin: 24px 0 0; padding: 0; } li { display: grid; grid-template-columns: 24px 52px 1fr 180px; gap: 8px; padding: 9px 0; border-bottom: 1px solid #d9d7d0; }
          i { width: 16px; height: 16px; border: 1.5px solid #17161a; border-radius: 3px; }
          small { color: #5c5a54; } .stop { font-weight: 700; border: 2px solid #8a5a00; color: #8a5a00; padding: 2px 8px; }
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
          <p :if={slip.stop}><span class="stop">{slip.stop}</span></p>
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
          <ul>
            <li>
              <small></small>
              <small>{gettext("Units")}</small>
              <small>{gettext("Item")}</small>
              <small>{gettext("SKU")}</small>
            </li>
            <li :for={line <- slip.lines}>
              <i></i>
              <strong>{Localized.number(line.quantity)}</strong>
              <div>
                <bdi>{line.name}</bdi>
                <div :if={line.variant_name not in [nil, ""]}>
                  <small><bdi>{line.variant_name}</bdi></small>
                </div>
              </div>
              <bdi>{line.sku}</bdi>
            </li>
          </ul>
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
