# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Words do
  @moduledoc """
  What the emails and the pages behind their links say, in English, and how it is said in another language.

  Commerce ships no translation. Each English text is a key of the site (`MishkaCmsCore.Runtime.Translations`), in every language of
  the site, and is translated on the CMS page Translations. Where nobody did, the English stands.

  The small words are here, by the name `said/2` takes. The heading, the text and the button of an email stand beside its kind
  (`MishkaCommerce.Mail.Kind`, `MishkaCommerce.Plugin.Email`). A word in braces is `{days}` in a text and `%{days}` in its key, as the
  page Translations knows it, so a translation may have it as `%{days}` or as `{$days}` (`translated/3`).
  """

  alias MishkaCmsCore.Runtime.{Languages, Message, Translations}
  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCommerce.Mail.{Braces, Kind}

  @said %{
    hello: "Hello,",
    hello_name: "Hi %{name},",
    test: "Test",
    is_a_test: "This is a test. No order was made.",
    answer_us: "Questions? Answer this email.",
    write_us: "Questions? Write to the shop.",
    said_yes: "You get this because you said yes to our emails.",
    asked_us: "You asked us to tell you.",
    stop: "Stop these emails",
    order_number: "Order number",
    items: "Items",
    discount: "Discount",
    delivery: "Delivery",
    tax: "Tax",
    credit: "Store credit",
    total: "Total",
    given_back: "Given back",
    still_to_pay: "Still to pay",
    how_to_pay: "How to pay",
    pickup_place: "Pickup place",
    hours: "Hours",
    code: "Your code",
    your_order: "Your order",
    cancelled: "This order was cancelled.",
    arrived: "It has arrived.",
    on_its_way: "It is on its way.",
    ready: "It is ready to be picked up.",
    packing: "We are packing it.",
    pay_now: "Pay now",
    choose_way: "Choose how to pay.",
    nothing_to_pay: "Nothing is left to pay.",
    pay_page_down: "The payment page did not open. Try again in a moment.",
    stop_them?: "Do you want no more emails like this?",
    orders_still: "Emails about your own orders still come.",
    stopped: "You get no more emails like this from us.",
    send_again: "Send them again",
    come_again: "You get our emails again.",
    your_address?: "Is this your address?",
    yes: "Yes, tell me",
    we_write: "Thank you. We write to you when it is back.",
    dead_link: "This link does not work any more."
  }

  @doc "A small word by its name, or the button of a kind by its English, in the language and for the site that are spoken (`speaking/3`)."
  @spec said(atom() | String.t(), keyword()) :: String.t()
  def said(word, bindings \\ [])
  def said("" <> english, bindings), do: Translations.translate(english, bindings)
  def said(name, bindings), do: @said |> Map.fetch!(name) |> said(bindings)

  @doc "Runs `fun` with the words of the site and the numbers of the reader, and gives the process back its own."
  @spec speaking(String.t(), String.t(), (-> result)) :: result when result: term()
  def speaking(language, site_id, fun) do
    before = Translations.site()
    Translations.put_site(site_id)
    answer = Languages.speaking(language, fun)
    Translations.put_site(before)
    answer
  end

  @doc """
  The heading and the text of an email as the page Translations has them for `language`, with their words in braces, or nil. Both or
  none: a heading of one language over a text of another is no email.
  """
  @spec translated(Kind.t(), String.t(), String.t()) ::
          %{heading: String.t(), text: String.t()} | nil
  def translated(%{heading: heading, text: text}, language, site_id) do
    Languages.speaking(language, fn ->
      with "" <> heading <- row(heading, language, site_id),
           "" <> text <- row(text, language, site_id),
           do: %{heading: heading, text: text}
    end)
  end

  defp row(english, language, site_id) do
    words = Braces.used(english)

    with {_value, %{} = parsed} <- TranslationsState.message(site_id, language, key(english)),
         {:ok, said} <- Message.format(parsed, Map.new(words, &{&1, "{#{&1}}"}), bidi: :none),
         :ok <- Braces.check(said, words) do
      said
    else
      _not_there -> nil
    end
  end

  defp key(english), do: String.replace(english, ~r/\{([a-z][a-z0-9_]*)\}/, "%{\\1}")

  @doc "What the page Translations has to have for one email: its heading, its text and its button."
  @spec of(Kind.t()) :: [String.t()]
  def of(%{heading: heading, text: text, button: button}),
    do: Enum.uniq([key(heading), key(text), button])

  @doc "What Commerce says by itself, in its emails and behind their links, for `c:MishkaCommerce.Area.words/0`."
  @spec all() :: [String.t()]
  def all, do: Enum.uniq(Map.values(@said) ++ Enum.flat_map(Kind.own(), &of/1))

  @doc "What the plugins of a store say in their emails, which no area can know."
  @spec brought(String.t()) :: [String.t()]
  def brought(site_id) do
    for %{plugin: plugin} = kind <- Kind.all(site_id), plugin != nil, key <- of(kind), do: key
  end
end
