# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Hooks.Needs do
  @moduledoc "The returns that wait for a yes or a no, and those that are back while their buyer waits for the money or another one."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.Need,
    key: "returns_waiting",
    label: gettext_noop("Returns to answer"),
    summary: gettext_noop("Returns that wait for an answer, or came back and are not settled."),
    permissions: ["admin:dashboard:commerce:return"]

  alias MishkaCommerce.Returns.ReturnList

  @page "/admin/dashboard/commerce/returns?returns_filter_lane="

  @impl true
  def lines(user) do
    waiting = ReturnList.waiting(user)

    [
      %{
        id: "returns_asked",
        title: gettext("A return needs your answer"),
        count: waiting.asked,
        icon: "undo",
        tone: :warn,
        priority: 25,
        link: @page <> "asked"
      },
      %{
        id: "returns_came",
        title: gettext("A return came back, and its buyer waits"),
        count: waiting.came,
        icon: "box",
        tone: :warn,
        priority: 26,
        link: @page <> "came"
      }
    ]
  end
end
