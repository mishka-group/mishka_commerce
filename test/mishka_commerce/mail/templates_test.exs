# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.TemplatesTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCmsCore.Test.Text, only: [unmarked: 1]
  import MishkaCommerce.Test.{Mail, Sales}
  import Swoosh.TestAssertions

  alias MishkaCommerce.Mail.{Kind, Templates, Words}
  alias MishkaCommerce.Store.Helpers.Changes
  alias MishkaCommerceWeb.Shared.StoreName

  defp kiln, do: world() |> store(:kiln) |> speaks(["en", "es", "fr"]) |> person(:owner)

  defp writes(world, email, language, heading, text) do
    act(world, "writes #{email}", fn world ->
      Templates.write(email, %{language: language, heading: heading, text: text}, as(world))
    end)
  end

  defp words(world, email, language) do
    {:ok, kind} = Kind.fetch(email, site_id(world))
    Templates.words(kind, Templates.of(email, site_id(world)), language, site_id(world))
  end

  test "a language is written alone, and one that is not gets the main language of the store" do
    world =
      kiln()
      |> writes("confirm", "en", "Thank you, {name}", "We pack it by hand.")
      |> assert_ok()

    assert %{heading: "Thank you, {name}", source: :own} = words(world, "confirm", "en")
    assert %{language: "en", heading: "Thank you, {name}"} = words(world, "confirm", "fr")

    world = writes(world, "confirm", "fr", "Merci", "Nous préparons votre commande.")
    assert %{heading: "Merci"} = words(world, "confirm", "fr")
    assert %{heading: "Thank you, {name}"} = words(world, "confirm", "en")
  end

  test "what the store wrote wins over the page Translations, and that over English" do
    {:ok, kind} = Kind.fetch("wait", site_id(world = kiln()))
    [heading, text, _button] = Words.of(kind)
    assert text =~ "%{days}"
    assert %{source: :english, language: "en"} = words(world, "wait", "es")

    world = translates(world, "es", %{heading => "Esperamos tu pago"})
    assert %{source: :english} = words(world, "wait", "es")

    for said <- ["Lo guardamos %{days}.", "Lo guardamos {$days}."] do
      translates(world, "es", %{text => said})

      assert %{source: :translations, language: "es", text: "Lo guardamos {days}."} =
               words(world, "wait", "es")
    end

    world = writes(world, "wait", "es", "Falta tu pago", "Tienes {days}.") |> assert_ok()
    assert %{source: :own, heading: "Falta tu pago"} = words(world, "wait", "es")
    assert %{source: :english} = words(world, "wait", "en")

    translates(world, "en", %{heading => "Still waiting", text => "For {$days}."})
    assert %{source: :translations, heading: "Still waiting"} = words(world, "wait", "en")
  end

  test "goes back to our text, one language at a time" do
    world = kiln() |> writes("confirm", "en", "A", "B") |> writes("confirm", "es", "C", "D")

    world =
      world |> act("resets", &Templates.reset("confirm", "en", as(&1))) |> assert_ok()

    assert %{source: :english, heading: "Thank you for your order"} =
             words(world, "confirm", "en")

    assert %{source: :own, heading: "C"} = words(world, "confirm", "es")
  end

  for {wrong, why} <- [
        {"Hi {nmae}", "a word nobody knows"},
        {"Hi {days}", "a word of another email"},
        {"Hi {name", "a brace left open"},
        {"Hi name}", "a brace left alone"}
      ] do
    test "refuses #{why}, so that no buyer reads a brace" do
      kiln()
      |> writes("confirm", "en", unquote(wrong), "Text")
      |> assert_refused("is not a word this email knows")
    end
  end

  test "refuses a heading and a text that are too long or empty" do
    kiln()
    |> writes("confirm", "en", String.duplicate("a", 71), "Text")
    |> assert_refused()
    |> writes("confirm", "en", "Heading", String.duplicate("a", 401))
    |> assert_refused()
    |> writes("confirm", "en", "  ", "Text")
    |> assert_refused()
  end

  test "what a buyer is called stands in the text as it is, and never as HTML or as another word" do
    world =
      kiln()
      |> writes("confirm", "en", "Thank you, {name}", "From {store}.")
      |> sold(:mug, customer_name: "<b>{store}</b>")
      |> mails_go()

    store = StoreName.of(site_id(world))

    assert_email_sent(fn email ->
      refute email.html_body =~ "<b>{store}"
      assert email.html_body =~ "Thank you, &lt;b&gt;{store}&lt;/b&gt;"
      assert email.text_body =~ "From #{store}."
    end)
  end

  test "an email that is off is not sent, and goes again when it is on" do
    world = kiln() |> act("off", &Templates.switch("confirm", false, as(&1)))
    assert [] = world |> sold(:one) |> mails_go() |> letters("confirm")

    world = act(world, "on", &Templates.switch("confirm", true, as(&1)))
    assert [%{state: :sent}] = world |> sold(:two) |> mails_go() |> letters("confirm")
  end

  test "words and switches are of one store" do
    world =
      kiln()
      |> writes("confirm", "en", "Only here", "Text")
      |> act("off", &Templates.switch("confirm", false, as(&1)))
      |> store(:tea)
      |> person(:owner)

    assert %{source: :english} = words(world, "confirm", "en")
    assert [%{state: :sent}] = world |> sold(:mug) |> mails_go() |> letters("confirm")
  end

  test "asks for the permission of the storefront" do
    kiln()
    |> person(:packer)
    |> writes("confirm", "en", "Heading", "Text")
    |> assert_refused("forbidden")
  end

  test "what somebody changed of an email is in the store's history, in words" do
    world = world() |> store(:kiln) |> person(:owner)
    {:ok, _template} = Templates.switch("shipped", false, as(world))

    assert [%{text: text, area: "Emails"} | _older] =
             Changes.last(site_id(world), person(world), 5)

    assert unmarked(text) == "The email Your parcel is on its way was switched off"
  end
end
