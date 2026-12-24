# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.PolicyTexts do
  @moduledoc """
  The first wording of each page of rules Commerce has, for `MishkaCommerce.Storefront.Policies`. It is written here in English
  and said in the language of the shop's page through the catalogue of the site, where whoever runs the site translates it
  (`mix mishka_cms_core.gettext.collect`). With no translation there it is the English, and `said/3` tells so.

  It is kept as the text of a page from then on, so it is said with no bidi marks (`MishkaCmsCore.Localized.plain/3`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Gettext, as: Catalogue
  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages

  @refunds [
    {gettext_noop("Sending something back"),
     gettext_noop(
       "You have 14 days after you receive your order to tell us you want to send it back. Write to us, and we answer with the address and the next steps.\n\nWhat you send back has to be unused and in its own packaging."
     )},
    {gettext_noop("What you get back"),
     gettext_noop(
       "We give back what you paid for the product, and the cheapest delivery we offered, within 14 days after we have it. The money goes to the way you paid with.\n\nYou pay for sending it back, unless it was broken or not what you ordered."
     )},
    {gettext_noop("Broken or wrong"),
     gettext_noop(
       "If something arrives broken, or is not what you ordered, write to {$store} with a photo. We send another one or give your money back, and the delivery costs you nothing."
     )}
  ]

  @privacy [
    {gettext_noop("What we keep"),
     gettext_noop(
       "{$store} keeps your name, your address, your email and what you bought, because we cannot send an order or answer a question without them.\n\nWe do not keep the number of your card. The company that takes the payment does."
     )},
    {gettext_noop("Who sees it"),
     gettext_noop(
       "The people who pack and answer your order, the company that delivers it and the one that takes the payment. We sell nothing of it to anybody."
     )},
    {gettext_noop("What you can ask"),
     gettext_noop(
       "You may ask for a copy of what we keep of you, and ask us to correct or delete it. We keep an order as long as the law says a shop must."
     )}
  ]

  @terms [
    {gettext_noop("Who you buy from"),
     gettext_noop(
       "When you buy here, {$store} is the seller.\n\n{$seller}\n\nWrite to us about your order, and we answer."
     )},
    {gettext_noop("Your order"),
     gettext_noop(
       "Your order is agreed when we confirm it by email. If a price was a clear mistake, or something is not there any more, we tell you and give back what you paid."
     )},
    {gettext_noop("Prices"),
     gettext_noop(
       "The price on the page is what you pay for the product. The delivery, and the tax where it is not in the price, are shown before you pay."
     )},
    {gettext_noop("If something goes wrong"),
     gettext_noop(
       "Write to us first, and we look for a way out together. Your rights as a buyer in your country stay as they are."
     )}
  ]

  @delivery [
    {gettext_noop("Where we deliver"),
     gettext_noop(
       "The countries we deliver to, with the price for each, are shown in the checkout before you pay."
     )},
    {gettext_noop("How long it takes"),
     gettext_noop(
       "We pack an order within two working days. How long the way takes is shown beside each kind of delivery."
     )},
    {gettext_noop("If it does not arrive"),
     gettext_noop(
       "Write to {$store} when a parcel is more than a week late. We look for it, and send it again or give your money back."
     )}
  ]

  @texts %{
    "refunds" => @refunds,
    "privacy" => @privacy,
    "terms" => @terms,
    "delivery" => @delivery
  }

  @doc "The parts of the page `slug` for a store, and whether any of it is in English while its language is another."
  @spec said(String.t(), String.t(), %{name: String.t(), seller: String.t() | nil}) ::
          {[%{title: String.t(), text: String.t()}], boolean()}
  def said(slug, language, %{name: name, seller: seller}) do
    texts = Map.get(@texts, slug, [])
    bindings = %{store: name, seller: seller || ""}

    Languages.speaking(language, fn ->
      parts =
        for {title, text} <- texts,
            do: %{
              title: Localized.plain("default", title),
              text: Localized.plain("default", text, bindings)
            }

      {parts,
       Enum.any?(texts, fn {title, text} ->
         english?(title, bindings) or english?(text, bindings)
       end)}
    end)
  end

  @doc "`label`, a message of the catalogue, in `language`, for the title of a page."
  @spec title(String.t(), String.t()) :: String.t()
  def title(label, language),
    do: Languages.speaking(language, fn -> Localized.plain("default", label) end)

  defp english?(message, bindings) do
    locale = Gettext.get_locale(Catalogue)

    locale != "en" and
      match?({:default, _said}, Catalogue.lgettext(locale, "default", nil, message, bindings))
  end
end
