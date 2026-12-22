# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.DesignTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.{Design, ThumbBar}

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
end
