# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Kind do
  @moduledoc """
  One email a store can send: what it is called, when it goes and what stands in it. Commerce's own are in `own/0`, those of the
  plugins come from `MishkaCommerce.Plugin.Email`, and `all/1` has both for a store, in the order of the page Emails.

    * `needed` - an email of the order itself. The seller is asked once more before it is switched off;
    * `advert` - one the buyer did not need: only for who said yes to emails, with a link that stops them;
    * `asked` - one its reader asked for by themself, with the same link and no other yes.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Delivery, Plugins}
  alias MishkaCommerce.Plugin.Email
  alias MishkaCommerce.Storefront.Kit

  @file_of_texts "texts.json"

  guardedstruct do
    field :key, String.t(), enforce: true
    field :label, String.t(), enforce: true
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

    built(
      Map.merge(
        Map.take(said, [:key, :label, :icon, :group, :button, :needed, :advert, :items]),
        %{goes: said.summary, on: said.on_by_default, plugin: plugin}
      )
    )
  end

  @doc "Whether an email about nothing the buyer did for sure has the link that stops it."
  @spec stoppable?(t()) :: boolean()
  def stoppable?(%{advert: advert, asked: asked}), do: advert or asked

  @doc "The words Commerce or the plugin ships for the email in `language`, or in one it falls back to; nil for none."
  @spec shipped(t(), String.t()) :: Email.words() | nil
  def shipped(kind, language), do: kind |> texts() |> Kit.nearest(language)

  defp texts(%{plugin: nil, key: key}), do: Map.fetch!(shipped(), key)

  defp texts(%{plugin: plugin}) do
    for {language, %{heading: heading, text: text}} <- plugin.texts(),
        into: %{},
        do: {language, %{heading: heading, text: text}}
  end

  # sobelow_skip ["Traversal.FileModule"]
  defp shipped do
    case :persistent_term.get(__MODULE__, nil) do
      nil ->
        [:code.priv_dir(:mishka_commerce), "mail", @file_of_texts]
        |> Path.join()
        |> File.read!()
        |> Jason.decode!()
        |> Map.new(fn {key, said} -> {key, Map.new(said, &words/1)} end)
        |> tap(&:persistent_term.put(__MODULE__, &1))

      kept ->
        kept
    end
  end

  defp words({language, %{"heading" => heading, "text" => text}}),
    do: {language, %{heading: heading, text: text}}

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
          label: gettext("Order confirmed"),
          goes: gettext("Right after the payment"),
          icon: "receipt",
          group: "orders",
          button: "See the order",
          needed: true
        },
        %{
          key: "wait",
          label: gettext("We wait for your payment"),
          goes: gettext("Bank transfer and pay-at-a-store orders"),
          icon: "clock",
          group: "orders",
          button: "Pay now",
          words: ["days"]
        },
        %{
          key: "shipped",
          label: gettext("Your parcel is on its way"),
          goes: gettext("When the parcel is handed over, with the tracking link"),
          icon: "truck",
          group: "orders",
          button: "Track the parcel"
        },
        %{
          key: "delivered",
          label: gettext("It has arrived"),
          goes: gettext("When the courier reports the delivery"),
          icon: "home",
          group: "orders",
          button: "See the order"
        },
        %{
          key: "refund",
          label: gettext("Your refund is sent"),
          goes: gettext("When a refund is made"),
          icon: "undo",
          group: "money",
          button: "See the order",
          needed: true
        },
        %{
          key: "payfail",
          label: gettext("The payment did not work"),
          goes: gettext("With a link to pay again, while the order is kept"),
          icon: "warn",
          group: "money",
          button: "Pay now",
          words: ["days"]
        },
        %{
          key: "retok",
          label: gettext("Your return is approved"),
          goes: gettext("With the label to send it back"),
          icon: "box",
          group: "returns",
          button: "Print the label",
          later: true
        },
        %{
          key: "cart1",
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
          label: gettext("Ready for pickup"),
          goes: gettext("When a pickup order is packed, with the address"),
          icon: "store",
          button: "See the pickup place"
        },
        %{
          key: "backask",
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
          label: gettext("It is back in stock"),
          goes: gettext("To buyers who pressed \"Tell me\" on a sold out product"),
          icon: "box",
          button: "See the product",
          items: false,
          asked: true
        },
        %{
          key: "paylink",
          label: gettext("Pay for the change to your order"),
          goes: gettext("When a changed order costs more, with a payment link"),
          icon: "card",
          button: "Pay now"
        },
        %{
          key: "mydata",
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
