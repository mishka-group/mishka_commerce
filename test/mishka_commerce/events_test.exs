# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.EventsTest do
  use ExUnit.Case, async: true

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerce.Events
  alias MishkaInstaller.Event.Hook

  test "a name is one of four sorts, once, and has a function of its own" do
    assert Events.all() == Enum.uniq(Events.all())

    for "commerce:" <> rest = name <- Events.all() do
      function = rest |> String.replace(":", "_") |> String.to_existing_atom()
      assert apply(Events, function, []) == name
    end
  end

  test "each place is a slot the core draws, one place for one spot" do
    spots =
      for name <- Events.places() do
        {:ok, %{kind: kind} = place} = Events.place(name)
        assert kind in PageParts.kinds(), "#{name} is a #{kind}, which the core does not draw"
        place
      end

    assert spots == Enum.uniq(spots)
  end

  test "a list, a question and a notice are no place" do
    for name <- Events.lists() ++ Events.questions() ++ Events.notices(),
        do: assert(Events.place(name) == :error)
  end

  test "a list two pages name is one list" do
    assert Events.list(Events.discounts_kinds()) == Events.discount_kinds()
    assert Events.list(Events.fulfilment_carriers()) == Events.shipping_carriers()
    assert Events.list(Events.tax_services()) == Events.tax_services()
  end

  test "each question is asked before, and no notice is" do
    for name <- Events.questions(), do: assert(name =~ ":before_")
    for name <- Events.notices(), do: refute(name =~ ":before_")
  end

  test "the installer lists each notice, so a workflow can start on it, and no question of ours" do
    listed = for %{event: name} <- Hook.call("mishka_installer:event:discovery", []), do: name
    assert Events.notices() -- listed == []
    assert Events.questions() -- listed == Events.questions()
  end

  test "a question says what a plugin may change" do
    assert Events.changes(Events.cart_before_add()) == [:unit_price_minor]
    assert Events.changes(Events.order_before_place()) == []
  end
end
