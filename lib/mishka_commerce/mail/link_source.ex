# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.LinkSource do
  @moduledoc """
  What a page behind a link of an email shows, read once for its blocks (`MishkaCmsCore.Runtime.PageSource`) by the key in its
  address. The key is all there is to prove, so it opens one thing of one store and never says who the buyer is.

  A key of no order is `missing/0` of the core, so the site answers its own 404. A key nobody has on the other two pages reads as one that
  works, so no page tells who is written to.
  """

  use GuardedStruct

  alias MishkaCmsCore.Install.Extensions
  alias MishkaCmsCore.Runtime.PageSource
  alias MishkaCommerce.Mail.{BehindLink, Kind, LinkPages, Links, ParcelTrack, Sample, Words}
  alias MishkaCommerce.Returns.Offer

  @done %{
    order: %{"asked" => :asked, "refused" => :refused},
    pay: %{"failed" => :failed},
    stop: %{"stopped" => :stopped, "again" => :again},
    confirm: %{"yes" => :yes}
  }

  guardedstruct do
    field :kind, atom(), enforce: true

    field :done, atom(),
      doc:
        "What a press did: `:stopped` or `:again`, `:yes`, `:failed` for a provider's page that did not open, `:asked` or `:refused` for what is sent back."

    field :action, String.t(), doc: "Where a press goes, by a `POST`."
    field :back, struct(), doc: "What can be sent back of it, a `MishkaCommerce.Returns.Offer`."
    field :back_action, String.t(), doc: "Where the ask to send something back goes, by a `POST`."
    field :where, String.t(), doc: "Where the order is, in one sentence."
    field :lines, list(), default: []
    field :rows, list(), default: []

    field :parcels, list(struct()),
      default: [],
      doc: "What the order is sent in, each a `MishkaCommerce.Mail.ParcelTrack`."

    field :owed?, boolean(), default: false
    field :ways, list(), default: [], doc: "The ways to pay, `%{key:, label:}` each."
    field :pay, String.t(), doc: "The address where what is owed is paid."
  end

  @doc "What the page of `record` shows for the key in its address, `missing/0` of the core when it opens nothing or the site switched the shop off, nil for any other page."
  @spec read(map()) :: t() | :missing | nil
  def read(
        %{record: record, site_id: "" <> site_id, params: %{"token" => "" <> key} = params} =
          given
      ) do
    case LinkPages.kind(record) do
      nil ->
        nil

      kind ->
        if Extensions.active?(site_id, :mishka_commerce),
          do: behind(kind, key, given.language, site_id, @done[kind][params["done"]]),
          else: PageSource.missing()
    end
  end

  def read(_another_page), do: nil

  defp behind(kind, key, language, _site_id, done) when kind in [:stop, :confirm],
    do: struct!(__MODULE__, kind: kind, done: done, action: Links.press(kind, key, language))

  defp behind(kind, key, language, site_id, done) do
    case BehindLink.order(key, site_id) do
      {:ok, _letter, order} -> of_order(kind, key, order, language, done)
      :error -> PageSource.missing()
    end
  end

  defp of_order(kind, key, %{site_id: site_id} = order, language, done) do
    ways = for %{key: way, label: label} <- BehindLink.ways(order), do: %{key: way, label: label}

    shown = %{
      kind: kind,
      done: done,
      action: Links.press(:pay, key, language),
      where: Words.speaking(language, site_id, fn -> BehindLink.where(order) end),
      parcels: Words.speaking(language, site_id, fn -> ParcelTrack.of(order) end),
      back: if(kind == :order, do: Words.speaking(language, site_id, fn -> Offer.of(order) end)),
      back_action: Links.press(:return, key, language),
      owed?: BehindLink.owed?(order),
      ways: ways,
      pay: if(ways != [], do: LinkPages.address(:pay, key, language, site_id))
    }

    struct!(__MODULE__, Map.merge(shown, BehindLink.told(order, language)))
  end

  @doc "What the page after an order shows of it: the same, with no key and nothing to press."
  @spec bought(struct(), String.t()) :: t()
  def bought(%{} = order, language) do
    shown = %{kind: :order, owed?: BehindLink.owed?(order)}
    struct!(__MODULE__, Map.merge(shown, BehindLink.told(order, language)))
  end

  @doc "What the preview of a page shows in one of its states, made of a product of the shop and of no order."
  @spec sample(String.t(), String.t(), String.t()) :: t() | nil
  def sample("order", language, site_id), do: sampled(:order, language, site_id)

  def sample("back", language, site_id) do
    %{lines: lines} = source = sampled(:order, language, site_id)
    offer = Words.speaking(language, site_id, fn -> Offer.sample(lines, site_id) end)
    %{source | parcels: [], back: offer, back_action: "#"}
  end

  def sample("pay", language, site_id), do: sampled(:pay, language, site_id)

  def sample(state, _language, _site_id) do
    case state do
      "stop" -> struct!(__MODULE__, kind: :stop, action: "#")
      "stopped" -> struct!(__MODULE__, kind: :stop, done: :stopped, action: "#")
      "confirm" -> struct!(__MODULE__, kind: :confirm, action: "#")
      "yes" -> struct!(__MODULE__, kind: :confirm, done: :yes, action: "#")
      _another -> nil
    end
  end

  defp sampled(kind, language, site_id) do
    letter = Enum.find(Kind.own(), &(&1.key == "confirm"))
    %{bought: %{lines: lines, rows: rows}} = Sample.about(letter, language, site_id)

    struct!(__MODULE__,
      kind: kind,
      action: "#",
      lines: lines,
      rows: rows,
      parcels:
        if(kind == :order,
          do: Words.speaking(language, site_id, fn -> ParcelTrack.sample(lines) end),
          else: []
        ),
      owed?: kind == :pay,
      ways: if(kind == :pay, do: [%{key: "card", label: "Card"}], else: [])
    )
  end
end
