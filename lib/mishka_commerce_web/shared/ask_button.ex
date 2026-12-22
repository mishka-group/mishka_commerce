# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.AskButton do
  @moduledoc """
  "Ask Automation": asks Mishka Automation for a draft of one job, where a page has one (#22).

      <AskButton.button job="commerce.report_answer" usable={@automation?} />

  Commerce runs without Mishka Automation, so the page says whether it can be used on this store
  (`usable`); without it nothing is drawn. A press sends the page `"commerce_ask"` with the job's name.
  What comes back is a draft: nothing changes until a person accepts it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.Components
  alias Phoenix.LiveView.JS

  attr(:job, :string, required: true)
  attr(:usable, :boolean, required: true)
  attr(:title, :string, default: nil, doc: "what it will write, on hover")
  attr(:testid, :string, default: "commerce-ask")

  @spec button(map()) :: Phoenix.LiveView.Rendered.t()
  def button(assigns) do
    ~H"""
    <Components.action_button
      :if={@usable}
      icon="spark"
      class="border-[#dcdaf7]! text-[#4f4bcc]!"
      phx-click={JS.push("commerce_ask", value: %{job: @job})}
      title={@title}
      aria-haspopup="dialog"
      data-testid={@testid}
    >
      {gettext("Ask Automation")}
    </Components.action_button>
    """
  end
end
