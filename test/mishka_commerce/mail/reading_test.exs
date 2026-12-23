# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.ReadingTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.{Catalogue, Mail, Sales}
  import Swoosh.TestAssertions

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Mail.{Braces, Html, Kind, Plain, Sample, Templates, Writer}
  alias MishkaCommerceWeb.Shared.StoreName

  @marks ~r/[\x{200E}\x{200F}\x{061C}\x{202A}-\x{202E}\x{2066}-\x{2069}]/u

  defp sheet(world, kind, language) do
    site_id = site_id(world)
    words = Templates.words(kind, nil, language, site_id)
    {:ok, sheet} = Writer.sheet(kind, words, nil, Sample.about(kind, language, site_id))
    sheet
  end

  test "every email is written in every language Commerce ships, with nothing left open" do
    world = world() |> store(:kiln) |> speaks(["en", "es", "ja", "ar", "fa"]) |> live(:mug)

    for %{key: key} = kind <- Kind.own(), language <- ["en", "es", "ja", "ar", "fa"] do
      sheet = sheet(world, kind, language)
      {html, plain} = {Html.render(sheet), Plain.render(sheet)}

      assert sheet.language == language, "#{key} in #{language}"
      assert html =~ ~s(lang="#{language}" dir="#{Languages.direction(language)}")
      assert Braces.used(html) == [] and Braces.used(plain) == []
      refute plain =~ @marks, "#{key} in #{language} has a direction mark in its plain text"
      refute plain =~ "%{"
      refute html =~ "<script"
      if sheet.button, do: assert(plain =~ sheet.button.href)
    end
  end

  test "a reader of the right-to-left gets the digits and the amounts of their language" do
    world = world() |> store(:dar) |> person(:owner)
    world = world |> sold(:mug, language: "ar", email: "sara@example.com") |> mails_go()
    assert [%{state: :sent, language: "ar"}] = letters(world, "confirm")

    assert_email_sent(fn email ->
      refute email.text_body =~ @marks
      assert email.html_body =~ ~s(dir="rtl")
      assert email.text_body =~ "شكرا"
    end)
  end

  test "it says it can be dark, and has colours of its own for it" do
    {:ok, kind} = Kind.fetch("confirm", site_id(world = store(world(), :kiln)))
    html = world |> sheet(kind, "en") |> Html.render()

    assert html =~ ~s(name="color-scheme" content="light dark")
    assert html =~ "prefers-color-scheme: dark"
  end

  test "a subject has no line in it, whatever a buyer is called" do
    world = world() |> store(:kiln) |> person(:owner)
    words = %{language: "en", heading: "Thank you, {name}", text: "Text"}
    {:ok, _template} = Templates.write("confirm", words, as(world))
    world |> sold(:mug, customer_name: "Mara\r\nBcc: all@example.com") |> mails_go()

    assert_email_sent(fn email -> assert not (email.subject =~ ~r/[\r\n]/) end)
  end

  test "a store that has no words of an update yet says ours, and never a mix of two languages" do
    site_id = world() |> store(:kiln) |> site_id()

    Writer.speaking("fa", site_id, fn ->
      assert Writer.said("See the order") == "دیدن سفارش"
      assert Writer.said("Hi %{name},", name: "Sara") =~ "Sara"
      refute Writer.said("Hi %{name},", name: "Sara") =~ "Hi"
    end)
  end

  test "a value stands at the far edge of its row, whatever letters are in it" do
    world = world() |> store(:dar) |> live(:mug)
    {:ok, kind} = Kind.fetch("confirm", site_id(world))
    assert world |> sheet(kind, "ar") |> Html.render() =~ ~r/align="left"[^>]*text-align:left/
    assert world |> sheet(kind, "en") |> Html.render() =~ ~r/align="right"[^>]*text-align:right/
  end

  test "a buyer is greeted as somebody who knows them would" do
    for {name, said} <- [
          {"Priya Nair", "Priya"},
          {"  Ana   María  Ruiz ", "Ana"},
          {"سارا کریمی", "سارا"},
          {"佐藤 健", "佐藤 健"},
          {"김 민준", "김 민준"},
          {"Dr. Okafor", "Dr. Okafor"},
          {"J. Okafor", "J. Okafor"},
          {"Mara", "Mara"},
          {"", nil},
          {nil, nil}
        ],
        do: assert(Writer.called(name) == said)

    world = world() |> store(:kiln) |> person(:owner)
    words = %{language: "en", heading: "Thanks, {name}", text: "Text"}
    {:ok, _template} = Templates.write("confirm", words, as(world))
    world |> sold(:mug, customer_name: "Priya Nair") |> mails_go()

    assert_email_sent(fn email ->
      assert email.subject =~ "Thanks, Priya ("
      assert email.text_body =~ "Hi Priya,"
    end)
  end

  test "it comes from the store by its name, until the store set another" do
    world = world() |> store(:kiln) |> person(:owner) |> sold(:mug) |> mails_go()
    name = StoreName.of(site_id(world))
    assert_email_sent(fn email -> assert {^name, _address} = email.from end)

    MishkaCmsCore.Settings.put("mailer.from_name", "The Kiln desk", site_id: site_id(world))
    world |> sold(:other) |> mails_go()
    assert_email_sent(fn email -> assert {"The Kiln desk", _address} = email.from end)
  end
end
