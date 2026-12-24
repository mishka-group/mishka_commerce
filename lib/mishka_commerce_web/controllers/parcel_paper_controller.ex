# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.ParcelPaperController do
  @moduledoc """
  What is printed for parcels, for who packs. Nothing of it has a price, an email or a phone:

    * `/admin/dashboard/commerce/shipments/papers?ids=...`: for each parcel an address label, unless a courier made one, and the slip of what is in it;
    * `/admin/dashboard/commerce/shipments/:id/label`: the label of the courier, as the courier made it (`c:MishkaCommerce.Plugin.Carrier.paper/1`);
    * `/admin/dashboard/commerce/fulfilment/list`: the pick list.

  Parcels are read as the person signed in, so one of another store is not there: that is the 404 of a missing page.
  """

  use Phoenix.Controller, formats: [:html]
  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCommerce.Delivery.{Couriers, Preparations.PickList}
  alias MishkaCommerceWeb.Parts.Delivery.{ParcelMoves, ParcelWords}
  alias MishkaCommerceWeb.Parts.Orders.OrderWords
  alias MishkaCommerceWeb.Shared.{Paper, StoreName}
  alias MishkaCommerceWeb.SidebarMenu

  @most 100
  @root "/admin/dashboard/commerce"

  @doc "The address of the papers of the parcels `ids`."
  @spec path([String.t()]) :: String.t()
  def path(ids),
    do: @root <> "/shipments/papers?" <> URI.encode_query(%{"ids" => Enum.join(ids, ",")})

  @doc "The address of the label a courier made for the parcel."
  @spec label_path(String.t()) :: String.t()
  def label_path(id), do: @root <> "/shipments/" <> id <> "/label"

  @doc "The address of the pick list on paper."
  @spec list_path() :: String.t()
  def list_path, do: @root <> "/fulfilment/list"

  @doc false
  def papers(%{assigns: %{current_user: %{id: _id} = user}} = conn, %{"ids" => ids})
      when is_binary(ids) do
    with true <- may?(user), [_first | _more] = parcels <- parcels(ids, user) do
      printed(conn, :sheets, %{papers: Enum.map(parcels, &paper/1)})
    else
      _none -> missing()
    end
  end

  def papers(_conn, _params), do: missing()

  @doc false
  def label(%{assigns: %{current_user: %{id: _id} = user}} = conn, %{"id" => id}) do
    with true <- may?(user), [parcel] <- parcels(id, user) do
      case Couriers.paper(parcel) do
        {:ok, %{type: type, body: body}} ->
          conn
          |> put_resp_header("cache-control", "no-store, private")
          |> send_download({:binary, body},
            filename: "label-#{id}",
            content_type: type,
            charset: nil,
            disposition: :inline
          )

        {:error, sentence} ->
          printed(conn, :sentence, %{sentence: sentence})
      end
    else
      _none -> missing()
    end
  end

  def label(_conn, _params), do: missing()

  @doc false
  def list(%{assigns: %{current_user: %{id: _id} = user}} = conn, _params) do
    if may?(user), do: printed(conn, :picks, %{rows: taken(user)}), else: missing()
  end

  def list(_conn, _params), do: missing()

  defp printed(conn, template, assigns) do
    more = %{
      nonce: conn.assigns[:csp_nonce],
      language: Gettext.get_locale(MishkaCmsCore.Gettext)
    }

    conn
    |> put_format("html")
    |> put_root_layout(false)
    |> put_layout(false)
    |> put_resp_header("cache-control", "no-store, private")
    |> put_view(html: __MODULE__)
    |> render(template, Map.merge(assigns, more))
  end

  defp may?(user) do
    AccessPermissions.match?(user, %{},
      permissions: SidebarMenu.permissions("commerce.fulfilment")
    )
  end

  defp missing, do: raise(NotFoundError, message: "File not found")

  defp parcels(ids, user) do
    ids =
      for id <- ids |> String.split(",", trim: true) |> Enum.take(@most),
          {:ok, id} <- [Ecto.UUID.cast(id)],
          do: id

    parcels = ids |> ParcelMoves.parcels(user) |> Map.new(&{&1.id, &1})
    for id <- ids, parcel = parcels[id], do: parcel
  end

  defp paper(%{site_id: site_id, goes_to: to} = parcel) do
    %{
      store: StoreName.of(site_id),
      title: ParcelWords.title(parcel),
      stop: stop(parcel),
      to: OrderWords.address(%{ship_to: to}),
      sent: ParcelWords.courier(parcel),
      number: parcel.tracking_number,
      lines: parcel.lines,
      units: OrderWords.items(parcel.pieces),
      told: parcel.slip_lines,
      label?: parcel.way == :sent and parcel.label_ref == nil
    }
  end

  defp stop(%{test: true}), do: gettext("A test order. Do not send it.")
  defp stop(%{state: :opened}), do: gettext("It was opened again. Do not send it.")
  defp stop(%{order_state: :ended}), do: gettext("Canceled. Do not send it.")
  defp stop(%{order_money: :refunded}), do: gettext("The money went back. Do not send it.")
  defp stop(%{order_state: :on_hold}), do: gettext("On hold. Do not send it yet.")
  defp stop(_goes_on), do: nil

  defp taken(user) do
    for row <- PickList.rows(user),
        do: %{name: row.name, variant_name: row.options, sku: row.sku, quantity: row.pieces}
  end

  @doc false
  def sheets(assigns) do
    ~H"""
    <Paper.sheets
      title={gettext("Papers of the parcels")}
      note={gettext("There is no price on them.")}
      language={@language}
      nonce={@nonce}
    >
      <%= for paper <- @papers do %>
        <article
          :if={paper.label? and is_nil(paper.stop)}
          class="label"
          data-testid="commerce-address-label"
        >
          <header>
            <strong>{paper.store}</strong>
            <small>{paper.title}</small>
          </header>
          <address>
            <div :for={line <- paper.to}><bdi>{line}</bdi></div>
          </address>
        </article>
        <article data-testid="commerce-parcel-slip">
          <header>
            <div>
              <h1>{paper.title}</h1>
              <small>{paper.sent}</small>
              <small :if={paper.number}><bdi>{paper.number}</bdi></small>
            </div>
            <div><strong>{paper.store}</strong></div>
          </header>
          <p :if={paper.stop}><span class="stop">{paper.stop}</span></p>
          <Paper.items lines={paper.lines} />
          <p :for={line <- paper.told}><bdi>{line}</bdi></p>
          <p><strong>{paper.units}</strong></p>
        </article>
      <% end %>
    </Paper.sheets>
    """
  end

  @doc false
  def picks(%{rows: _rows} = assigns) do
    ~H"""
    <Paper.sheets
      title={gettext("Pick list")}
      note={gettext("What to take off the shelf for the orders to pack.")}
      language={@language}
      nonce={@nonce}
    >
      <article data-testid="commerce-pick-paper">
        <h1>{gettext("Pick list")}</h1>
        <p :if={@rows == []}>{gettext("Nothing to pick")}</p>
        <Paper.items :if={@rows != []} lines={@rows} />
      </article>
    </Paper.sheets>
    """
  end

  @doc false
  def sentence(assigns) do
    ~H"""
    <Paper.sheets title={gettext("The label")} note={@sentence} language={@language} nonce={@nonce}>
      <article>
        <p>{@sentence}</p>
      </article>
    </Paper.sheets>
    """
  end
end
