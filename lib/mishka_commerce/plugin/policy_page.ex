# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.PolicyPage do
  @moduledoc """
  A plugin that brings a page of rules a shop needs, or a better text for one it has (`commerce:storefront:policies`).

      defmodule MyShop.CookiePolicy do
        use MishkaCommerce.Plugin.PolicyPage,
          key: "my_shop.cookies",
          label: "Cookies",
          summary: "What the shop keeps in a browser.",
          slug: "cookies",
          links: ["footer"]

        use Gettext, backend: MishkaCmsCore.Gettext

        alias MishkaCmsCore.Localized

        @impl true
        def text(%{name: name}) do
          text = gettext_noop("{$store} keeps your cart, and nothing else.")
          [%{title: gettext("What we keep"), text: Localized.plain("default", text, store: name)}]
        end
      end

  It is a row of the card Policy pages. "Start from a text" makes the page at `/policies/<slug>` as a draft with this text, and
  the seller reads it, changes it and publishes it: **a text of a plugin is never live by itself**. A slug Commerce has
  (`refunds`, `privacy`, `terms`, `delivery`) offers the plugin's text for that page.

  A page that has to say who sells declares `seller: true`, and its `text/1` is given `seller`, the lines to write there. They are of
  the settings of the store: who may not open those reads a line that says so in their place, and cannot publish the page.

  `text/1` is asked while the language of the shop is spoken, so a text of `gettext` is said in it as the catalogue of the site has it.
  Bring it in English and in no other language.

  The text is plain: a title and its paragraphs, and no HTML of it is kept.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :slug, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z][a-z0-9-]{1,39}$)",
      doc: "The end of its address."

    field :links, list(String.t()),
      default: ["footer"],
      doc: "Where the shop links to it: `footer`, `checkout`, `emails`."

    field :seller, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether the page has to say who sells, by the legal name and the address."

    callback :text,
             [
               store :: %{
                 required(:name) => String.t(),
                 required(:language) => String.t(),
                 required(:email) => String.t() | nil,
                 optional(:seller) => String.t()
               }
             ],
             [%{title: String.t(), text: String.t()}],
             doc: "The text to start from, said with gettext in the language that is spoken."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.storefront_policies()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
