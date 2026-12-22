# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.DesignTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias MishkaCommerceWeb.{Design, ThumbBar}
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Stock

  test "every state a record can be in has a tone and words" do
    for kind <- Design.kinds(), state <- Design.states(kind) do
      assert %{tone: tone, label: label, bg: "bg-" <> _, fg: "text-" <> _} =
               Design.entry(kind, state)

      assert tone in Design.tones()
      assert label != "", "#{kind} #{state} has no words"
    end
  end

  test "a state nobody named reads as itself, and shouts nothing" do
    assert %{tone: :mute, label: "Half packed"} = Design.entry(:product, :half_packed)
  end

  test "the thumb bar marks the page's own tab, and More for every other page" do
    assert ThumbBar.tab(MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index) ==
             "commerce.overview"

    assert ThumbBar.tab(MishkaCommerceWeb.Live.Admin.Dashboard.Settings.Index) == :more
    assert ThumbBar.tab(nil) == :more
  end

  test "a page under a tab marks the tab, and More for a reader who has no such tab" do
    assert marked(["admin:dashboard:commerce:catalogue"]) == ["commerce-thumb-products"]
    assert marked(["admin:dashboard:commerce:stock"]) == ["commerce-thumb-more"]
  end

  defp marked(permissions) do
    user = %{site_id: Ash.UUID.generate(), permissions: Enum.map(permissions, &%{name: &1})}

    (&ThumbBar.thumb_bar/1)
    |> render_component(page: Stock.Index, user: user, counts: %{})
    |> LazyHTML.from_fragment()
    |> LazyHTML.query("[class*='bg-[#f2f1fc]']")
    |> LazyHTML.attribute("data-testid")
  end
end
