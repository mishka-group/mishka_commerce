# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Kind do
  @moduledoc """
  One email a store can send: what it is called, when it goes and what stands in it. Commerce's own are in `own/0`, those of the
  plugins come from `MishkaCommerce.Plugin.Email`, and `all/1` has both for a store, in the order of the page Emails.

  What it says is English and the key of its translation (`MishkaCommerce.Mail.Words`).

    * `needed` - an email of the order itself. The seller is asked once more before it is switched off;
    * `advert` - one the buyer did not need: only for who said yes to emails, with a link that stops them;
    * `asked` - one its reader asked for by themself, with the same link and no other yes.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Delivery, Plugins}
  alias MishkaCommerce.Plugin.Email

  guardedstruct do
    field :key, String.t(), enforce: true
    field :label, String.t(), enforce: true

    field :heading, String.t(),
      enforce: true,
      doc: "What it says first, in English, and its subject."

    field :text, String.t(), enforce: true, doc: "In English, with its words in braces."

    field :instead, map(),
      default: %{},
      doc:
        "Texts for an order the usual one is not true of, in English, by the case (`MishkaCommerce.Mail.AsItIs`)."

    field :goes, String.t(), enforce: true, doc: "When it goes, for the seller."
    field :icon, String.t(), default: "mail"
    field :group, String.t(), default: "other"
    field :button, String.t(), default: "Visit the shop", doc: "A word of the site, in English."
    field :on, boolean(), default: true, doc: "Whether it goes in a store that never touched it."
    field :needed, boolean(), default: false
    field :advert, boolean(), default: false
    field :asked, boolean(), default: false
    field :items, boolean(), default: true
    field :takes_code, boolean(), default: false, doc: "Whether a discount code can stand in it."

    field :later, boolean(),
      default: false,
      doc: "Whether the part of Commerce that sends it is still to come."

    field :words, list(String.t()),
      default: [],
      doc: "The words in braces beside `name` and `store`."

    field :plugin, module(), doc: "The plugin that brings it."
  end

  @doc "What the store sends, Commerce's own and its plugins', in the order of the page."
  @spec all(String.t()) :: [t()]
  def all(site_id) do
    own = Enum.reject(own(), &(&1.key == "pickready" and not Delivery.on?(:pickup, site_id)))
    brought = Email |> Plugins.all(site_id) |> Enum.sort_by(& &1.info().order) |> Enum.map(&of/1)
    places = Map.new(Enum.with_index(Email.groups()))

    Enum.sort_by(own ++ brought, &places[&1.group])
  end

  @doc "The email `key` of the store, or `:error` for one it has not."
  @spec fetch(String.t(), String.t()) :: {:ok, t()} | :error
  def fetch(key, site_id) do
    case Enum.find(all(site_id), &(&1.key == key)) do
      nil -> :error
      kind -> {:ok, kind}
    end
  end

  defp of(plugin) do
    said = plugin.info()

    said
    |> Map.take([:key, :label, :icon, :group, :button, :needed, :advert, :items])
    |> Map.merge(plugin.words())
    |> Map.merge(%{goes: said.summary, on: said.on_by_default, plugin: plugin})
    |> built()
  end

  @doc "Whether an email about nothing the buyer did for sure has the link that stops it."
  @spec stoppable?(t()) :: boolean()
  def stoppable?(%{advert: advert, asked: asked}), do: advert or asked

  defp built(facts) do
    {:ok, kind} = builder(facts)
    kind
  end

  @doc "The emails of Commerce, whatever a store has switched on."
  @spec own() :: [t()]
  def own do
    Enum.map(
      [
        %{
          key: "confirm",
          heading: "Thank you for your order",
          text: "We are packing it now. You get another email when it leaves.",
          instead: %{
            packing_to_fetch:
              "We are packing it now. You get another email when you can pick it up.",
            ready: "It is packed and waits for you at the shop.",
            packed: "It is packed and leaves soon. You get another email when it does.",
            a_part_left:
              "A part of it is on its way to you already. You get another email when the rest leaves.",
            on_its_way: "It is packed and on its way to you already.",
            has_it: "You have it already. Keep this email as your receipt.",
            nothing_to_send: "Nothing has to be sent. Keep this email as your receipt."
          },
          label: gettext("Order confirmed"),
          goes: gettext("Right after the payment"),
          icon: "receipt",
          group: "orders",
          button: "See the order",
          needed: true
        },
        %{
          key: "wait",
          heading: "We wait for your payment",
          text: "Your order is kept for {days}. It is packed as soon as the money arrives.",
          label: gettext("We wait for your payment"),
          goes: gettext("Bank transfer and pay-at-a-store orders"),
          icon: "clock",
          group: "orders",
          button: "Pay now",
          words: ["days"]
        },
        %{
          key: "shipped",
          heading: "Your parcel is on its way",
          text: "It left us today. Follow it with the link below.",
          label: gettext("Your parcel is on its way"),
          goes: gettext("When the parcel is handed over, with the tracking link"),
          icon: "truck",
          group: "orders",
          button: "Track the parcel"
        },
        %{
          key: "delivered",
          heading: "It has arrived",
          text: "The courier says your parcel was delivered. We hope you like it.",
          label: gettext("It has arrived"),
          goes: gettext("When the courier reports the delivery"),
          icon: "home",
          group: "orders",
          button: "See the order"
        },
        %{
          key: "refund",
          heading: "Your refund is sent",
          text: "The money goes back the way you paid. It can take up to 5 working days.",
          instead: %{
            by_hand:
              "The shop gives you the money back by hand, such as by bank transfer or in cash. Ask us if you do not have it yet."
          },
          label: gettext("Your refund is sent"),
          goes: gettext("When a refund is made"),
          icon: "undo",
          group: "money",
          button: "See the order",
          needed: true
        },
        %{
          key: "payfail",
          heading: "The payment did not work",
          text: "Nothing was charged. Your order is kept for {days}, so you can pay again.",
          label: gettext("The payment did not work"),
          goes: gettext("With a link to pay again, while the order is kept"),
          icon: "warn",
          group: "money",
          button: "Pay now",
          words: ["days"]
        },
        %{
          key: "retok",
          heading: "Your return is approved",
          text: "Print the label, put it on the box and hand it to the courier.",
          instead: %{
            no_label: "Pack it well. The shop tells you how to send it.",
            shop: "Bring it to the shop in its opening hours. You need no label.",
            keep: "Keep it. You do not have to send anything back.",
            another_way: "Pack it well. The shop tells you how it comes back."
          },
          label: gettext("Your return is approved"),
          goes: gettext("With the label to send it back"),
          icon: "box",
          group: "returns",
          button: "Print the label"
        },
        %{
          key: "retno",
          heading: "Your return is not taken",
          text: "The shop cannot take it back. {reason}",
          label: gettext("Your return is not taken"),
          goes: gettext("When a return is declined, with your reason"),
          icon: "x",
          group: "returns",
          button: "See the order",
          words: ["reason"]
        },
        %{
          key: "cart1",
          heading: "You left something",
          text: "Your cart is saved. It is one press away.",
          label: gettext("You left something, 1 hour"),
          goes: gettext("First reminder of a cart with an email"),
          icon: "cart",
          group: "carts",
          button: "Back to your cart",
          advert: true,
          items: false,
          later: true
        },
        %{
          key: "cart2",
          heading: "Still thinking?",
          text: "Your cart waits for you. Stock is not held, so do not wait too long.",
          label: gettext("Still thinking, 24 hours"),
          goes: gettext("Second reminder"),
          icon: "cart",
          group: "carts",
          button: "Back to your cart",
          advert: true,
          items: false,
          later: true
        },
        %{
          key: "cart3",
          heading: "A small thank you",
          text: "Your cart is still here, with everything you chose.",
          label: gettext("A small thank you, 3 days"),
          goes: gettext("Third reminder, with a code if you set one"),
          icon: "tag",
          group: "carts",
          button: "Back to your cart",
          on: false,
          advert: true,
          items: false,
          takes_code: true,
          later: true
        },
        %{
          key: "welcome",
          heading: "Welcome",
          text: "Thank you for your first order. It is good to have you here.",
          label: gettext("Welcome"),
          goes: gettext("After the first order, with a code for the next one if you set one"),
          icon: "spark",
          group: "buyers",
          button: "Visit the shop",
          advert: true,
          items: false,
          takes_code: true
        },
        %{
          key: "pickready",
          heading: "Your order is ready for pickup",
          text:
            "It is packed and waits for you at the shop. The address and the hours are below.",
          label: gettext("Ready for pickup"),
          goes: gettext("When a pickup order is packed, with the address"),
          icon: "store",
          button: "See the pickup place"
        },
        %{
          key: "backask",
          heading: "Is this your address?",
          text:
            "Somebody asked us to tell you when it is back in stock. Say yes with the button, and we write once it is here. If it was not you, do nothing.",
          label: gettext("Is this your address?"),
          goes: gettext("To an address typed at \"Tell me\", before anything else is sent to it"),
          icon: "shield",
          button: "Yes, tell me",
          items: false,
          needed: true,
          asked: true
        },
        %{
          key: "backstock",
          heading: "It is back in stock",
          text: "You asked us to tell you. It is on the shelf again, and it may go fast.",
          label: gettext("It is back in stock"),
          goes: gettext("To buyers who pressed \"Tell me\" on a sold out product"),
          icon: "box",
          button: "See the product",
          items: false,
          asked: true
        },
        %{
          key: "paylink",
          heading: "Your order was changed",
          text:
            "The change costs a little more. Pay the difference with the link below and we pack it right away.",
          label: gettext("Pay for the change to your order"),
          goes: gettext("When a changed order costs more, with a payment link"),
          icon: "card",
          button: "Pay now"
        },
        %{
          key: "mydata",
          heading: "Your data file",
          text:
            "Here is everything we keep about you: your details, addresses and orders. The link works for 7 days.",
          label: gettext("Your data file"),
          goes: gettext("When a buyer asks for a copy of their data"),
          icon: "shield",
          button: "Download the file",
          items: false,
          needed: true,
          later: true
        },
        %{
          key: "credit",
          heading: "You have store credit",
          text: "We added credit to your balance. It is used first at your next checkout.",
          label: gettext("Store credit was added"),
          goes: gettext("When credit is added to the balance of a buyer"),
          icon: "coin",
          button: "Visit the shop",
          items: false
        }
      ],
      &built/1
    )
  end
end
