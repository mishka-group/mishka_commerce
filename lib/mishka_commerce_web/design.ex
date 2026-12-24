# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Design do
  @moduledoc """
  The colours and the words of the Commerce design, once: a tone for each mood, and one set of pill
  words for each kind of record. A page never spells a state's words or colours itself:

      <Components.state_pill kind={:payment} state={@order.payment_state} />

  The states are the ones the resources keep (`docs/plan/architecture.md`, section 3), with the
  design's words for them. A state with no words here is drawn muted with its own name, and
  `states/1` lists the known ones, so a resource's test can prove none of its states is left out.

  The hex colours are the light theme's. The CMS draws its dark theme by turning the whole admin
  over (`MishkaCmsCore.Layouts`), so they are right in both.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  @typedoc "A mood: fine, needs a look, wrong, news, quiet, or a plain second colour."
  @type tone :: :ok | :warn | :bad | :info | :mute | :blue

  @typedoc "What a pill draws."
  @type entry :: %{
          tone: tone(),
          label: String.t(),
          bg: String.t(),
          fg: String.t(),
          dot: String.t(),
          border: String.t()
        }

  @type kind ::
          :payment
          | :delivery
          | :line
          | :return
          | :shipment
          | :cart
          | :product
          | :stock
          | :discount
          | :plugin
          | :store
          | :payout
          | :provider
          | :delivery_attempt

  @tones %{
    ok: %{
      bg: "bg-[#edf7f1]",
      fg: "text-[#177a53]",
      dot: "bg-[#1f9d6b]",
      border: "border-[#cfe9dc]"
    },
    warn: %{
      bg: "bg-[#fdf3dc]",
      fg: "text-[#8a5a00]",
      dot: "bg-[#e0a23a]",
      border: "border-[#f0e1b8]"
    },
    bad: %{
      bg: "bg-[#fbeef1]",
      fg: "text-[#a23a52]",
      dot: "bg-[#c8546d]",
      border: "border-[#f0d5dc]"
    },
    info: %{
      bg: "bg-[#f2f1fc]",
      fg: "text-[#4f4bcc]",
      dot: "bg-[#6d69e6]",
      border: "border-[#dcdaf7]"
    },
    mute: %{
      bg: "bg-[#f2f1ec]",
      fg: "text-[#5c5a54]",
      dot: "bg-[#a8a5a0]",
      border: "border-[#e4e2dc]"
    },
    blue: %{
      bg: "bg-[#eef1fb]",
      fg: "text-[#3d55b8]",
      dot: "bg-[#3d55b8]",
      border: "border-[#d9dff5]"
    }
  }

  @states %{
    payment: [
      awaiting: {:warn, gettext_noop("Awaiting payment")},
      paid: {:ok, gettext_noop("Paid")},
      on_delivery: {:info, gettext_noop("Pay on delivery")},
      held: {:info, gettext_noop("Held on the card")},
      part_paid: {:warn, gettext_noop("Partly paid")},
      partly_refunded: {:info, gettext_noop("Partly refunded")},
      refunded: {:mute, gettext_noop("Refunded")},
      failed: {:bad, gettext_noop("Payment failed")},
      disputed: {:bad, gettext_noop("Disputed")},
      cancelled: {:mute, gettext_noop("Canceled")}
    ],
    delivery: [
      to_ship: {:warn, gettext_noop("To ship")},
      to_get_ready: {:warn, gettext_noop("To get ready")},
      on_hold: {:bad, gettext_noop("On hold")},
      packed: {:info, gettext_noop("Packed")},
      partly_shipped: {:info, gettext_noop("Partly shipped")},
      ready_for_pickup: {:info, gettext_noop("Ready for pickup")},
      on_its_way: {:info, gettext_noop("On its way")},
      delivered: {:ok, gettext_noop("Delivered")},
      handed_over: {:ok, gettext_noop("Handed over")},
      returned: {:mute, gettext_noop("Returned")},
      money_back: {:mute, gettext_noop("Nothing to send")},
      nothing_to_ship: {:mute, gettext_noop("Nothing to ship")},
      waits: {:mute, gettext_noop("Waits for payment")},
      cancelled: {:mute, gettext_noop("Canceled")}
    ],
    line: [
      to_pack: {:warn, gettext_noop("To pack")},
      packed: {:info, gettext_noop("Packed")},
      sent: {:info, gettext_noop("On its way")},
      handed_over: {:ok, gettext_noop("Handed over")},
      given_back: {:mute, gettext_noop("Given back")},
      sold_out: {:bad, gettext_noop("Sold out")},
      not_shipped: {:mute, gettext_noop("Not shipped")}
    ],
    return: [
      asked: {:warn, gettext_noop("Needs your answer")},
      accepted: {:info, gettext_noop("Approved, label sent")},
      declined: {:mute, gettext_noop("Declined")},
      on_its_way_back: {:info, gettext_noop("On its way back")},
      received: {:warn, gettext_noop("Back here, to settle")},
      refunded: {:ok, gettext_noop("Refunded")},
      replaced: {:ok, gettext_noop("Replaced")},
      closed: {:mute, gettext_noop("Closed")}
    ],
    shipment: [
      packed: {:warn, gettext_noop("Waits for the courier")},
      ready_for_pickup: {:info, gettext_noop("Ready for pickup")},
      handed_over: {:info, gettext_noop("With the courier")},
      on_its_way: {:info, gettext_noop("On its way")},
      out_for_delivery: {:info, gettext_noop("Out for delivery")},
      delivered: {:ok, gettext_noop("Delivered")},
      problem: {:bad, gettext_noop("Has a problem")},
      sent_back: {:mute, gettext_noop("Came back")},
      cancelled: {:mute, gettext_noop("Canceled")}
    ],
    cart: [
      open: {:info, gettext_noop("Still shopping")},
      checking_out: {:info, gettext_noop("At the checkout")},
      left: {:warn, gettext_noop("No reminder yet")},
      reminded: {:info, gettext_noop("Reminder sent")},
      no_email: {:mute, gettext_noop("No email")},
      ordered: {:ok, gettext_noop("Ordered")},
      won_back: {:ok, gettext_noop("Won back")},
      deleted: {:mute, gettext_noop("Deleted")}
    ],
    product: [
      live: {:ok, gettext_noop("Live")},
      draft: {:warn, gettext_noop("Draft")},
      hidden: {:mute, gettext_noop("Hidden")},
      archived: {:mute, gettext_noop("Archived")}
    ],
    stock: [
      in_stock: {:ok, gettext_noop("In stock")},
      low: {:warn, gettext_noop("Low")},
      sold_out: {:bad, gettext_noop("Sold out")}
    ],
    discount: [
      draft: {:mute, gettext_noop("Draft")},
      on: {:ok, gettext_noop("Active")},
      off: {:warn, gettext_noop("Paused")},
      scheduled: {:info, gettext_noop("Scheduled")},
      idle: {:bad, gettext_noop("Gives nothing")},
      used_up: {:mute, gettext_noop("Used up")},
      ended: {:mute, gettext_noop("Ended")}
    ],
    left_cart: [
      open: {:warn, gettext_noop("No reminder yet")},
      reminded: {:info, gettext_noop("Reminder sent")},
      no_email: {:mute, gettext_noop("No email")},
      no_yes: {:mute, gettext_noop("No yes to emails")},
      won: {:ok, gettext_noop("Won back")}
    ],
    plugin: [
      on: {:ok, gettext_noop("Running well")},
      failing: {:bad, gettext_noop("Fails often")},
      update: {:warn, gettext_noop("Update waits")},
      off: {:mute, gettext_noop("Off here")},
      library: {:mute, gettext_noop("Not installed")}
    ],
    store: [
      setting_up: {:info, gettext_noop("Setting up")},
      open: {:ok, gettext_noop("Open")},
      paused: {:warn, gettext_noop("Paused")},
      closed: {:mute, gettext_noop("Closed")}
    ],
    payout: [
      on_its_way: {:info, gettext_noop("On its way")},
      paid: {:ok, gettext_noop("In the bank")},
      sent_back: {:bad, gettext_noop("Sent back")}
    ],
    provider: [
      connected: {:ok, gettext_noop("Connected")},
      test: {:warn, gettext_noop("Test mode")},
      broken: {:bad, gettext_noop("Disconnected")},
      not_connected: {:mute, gettext_noop("Not connected")}
    ],
    delivery_attempt: [
      waiting: {:info, gettext_noop("Waiting")},
      sent: {:ok, gettext_noop("Answered")},
      lost: {:bad, gettext_noop("No answer")}
    ]
  }

  @doc """
  What keeps a photo or a colour as it is in the dark theme, where the CMS turns its whole admin over. One that stands in
  another that has it is turned twice.
  """
  @spec upright() :: String.t()
  def upright, do: "[[data-theme=dark]_&]:[filter:invert(1)_hue-rotate(180deg)]"

  @doc "The classes of one tone: `bg`, `fg`, `dot` and `border`."
  @spec tone(tone()) :: %{bg: String.t(), fg: String.t(), dot: String.t(), border: String.t()}
  def tone(tone), do: Map.fetch!(@tones, tone)

  @doc "Every tone."
  @spec tones() :: [tone()]
  def tones, do: Map.keys(@tones)

  @doc "Every kind of record with pill words."
  @spec kinds() :: [kind()]
  def kinds, do: Map.keys(@states)

  @doc "The states of `kind` that have words, in the order a record goes through them."
  @spec states(kind()) :: [atom()]
  def states(kind), do: @states |> Map.fetch!(kind) |> Keyword.keys()

  @doc """
  What the pill of a record's state draws: its tone and its words, in the reader's language. A state
  with no words here is muted and reads as its own name.
  """
  @spec entry(kind(), atom()) :: entry()
  def entry(kind, state) do
    case @states |> Map.fetch!(kind) |> Keyword.fetch(state) do
      {:ok, {tone, words}} ->
        pill(tone, Gettext.dgettext(MishkaCmsCore.Gettext, "default", words))

      :error ->
        pill(:mute, Phoenix.Naming.humanize(state))
    end
  end

  @doc "A pill of `tone` with words of the page's own."
  @spec pill(tone(), String.t()) :: entry()
  def pill(tone, label), do: tone |> tone() |> Map.merge(%{tone: tone, label: label})
end
