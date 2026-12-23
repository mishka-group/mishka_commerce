# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Email do
  @moduledoc """
  An email a store sends, beside those of Commerce (`commerce:emails:kinds`). The seller finds it in the list of the page Emails,
  switches it, changes its words in each language, tries it and sees what was sent, as every other.

      defmodule MyShop.HowDoYouLikeIt do
        use MishkaCommerce.Plugin.Email,
          key: "my_shop.review",
          label: "How do you like it?",
          summary: "Seven days after delivery",
          icon: "star",
          group: "buyers",
          button: "Write a review",
          advert: true

        @impl true
        def words do
          %{
            heading: "How do you like it, {name}?",
            text: "Two minutes of your time help the next buyer a lot."
          }
        end
      end

  Whoever knows the moment has it sent, as often as they like, and it goes out once for each `once`:

      MishkaCommerce.Mail.post(site_id, "my_shop.review", %{
        once: order.id, order_id: order.id, link: "https://shop.example/review/" <> order.id
      })

  With an `order_id` the address, the name and the language are those of the order, and its items stand in the email. Without one,
  give `to:`, `name:` and `language:`.

  `advert: true` is an email the buyer did not need: it goes only to a customer who said yes to emails, and has a link that stops
  them. An email of an order is not. `needed: true` asks the seller once more before it is switched off.

  All it says is English. Each text is a key of the site, translated on the CMS page Translations, and a store may write its own on
  the page Emails: a plugin ships no other language. `use MishkaCommerce.Test.EmailCase, plugin: MyShop.HowDoYouLikeIt` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  @groups ~w(orders money returns carts buyers other)

  @typedoc "What an email says, in English."
  @type words :: %{heading: String.t(), text: String.t()}

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(), default: "mail", doc: "The icon of its row."

    field :group, String.t(),
      default: "other",
      derives: "validate(enum=String[#{Enum.join(@groups, "::")}])",
      doc: "The heading it stands under: #{Enum.join(@groups, ", ")}."

    field :order, integer(),
      default: 100,
      derives: "validate(integer)",
      doc: "Where it stands in its group, low first."

    field :button, String.t(),
      default: "Visit the shop",
      doc:
        "What its button says, in English. A store says it in its own languages on the page Translations."

    field :needed, boolean(), default: false, derives: "validate(boolean)"
    field :advert, boolean(), default: false, derives: "validate(boolean)"

    field :items, boolean(),
      default: true,
      derives: "validate(boolean)",
      doc: "Whether the items and the total of its order stand in it."

    callback :words, [], words(),
      doc:
        "Its heading and text in English, with `{name}` where the name of the buyer goes. Up to 70 and 400 letters."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.emails_kinds()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)

  @doc "The headings of the list, in their order."
  @spec groups() :: [String.t()]
  def groups, do: @groups
end
