# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.EditGrid.Leaving do
  @moduledoc """
  "Leave the grid?", asked before what was typed into a grid and not saved is lost.

  Cancel in the grid's bar asks it in the grid itself. A press on a link of the admin is held by the guard and sent to the page
  as `"leaving"`, so a page with a grid attaches the answer once, after `MishkaCmsCoreWeb.Live.Admin.Ask.attach/1`, whose window
  asks it:

      socket |> Ask.attach() |> Leaving.attach()

  A closed or reloaded tab is asked about by the browser, in its own words.

  The guard is `PbLeaveGuard` of the admin's own bundle (`mishka_cms_builder`): no `Phoenix.LiveView.JS` command can hear a tab
  close, or hold a link of the menu, which the page does not draw.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaGervaz.Helpers, only: [dynamic_component: 1]
  import Phoenix.LiveView, only: [attach_hook: 4, push_navigate: 2]

  alias MishkaCmsCoreWeb.Live.Admin.Ask

  @doc "Answers a held link on the page: the question, and the link's page once it is answered."
  @spec attach(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def attach(socket), do: attach_hook(socket, :commerce_grid_leaving, :handle_event, &held/3)

  defp held("leaving", %{"to" => "/" <> rest = to}, socket)
       when binary_part(rest, 0, 1) not in ["/", "\\"],
       do: {:halt, Ask.ask(socket, words(), nil, &push_navigate(&1, to: to))}

  defp held("leaving", _nowhere, socket), do: {:halt, socket}
  defp held(_another, _params, socket), do: {:cont, socket}

  defp words do
    [
      title: gettext("Leave the grid?"),
      body: gettext("What you changed in it is not saved, and is lost."),
      tone: :danger,
      confirm_label: gettext("Leave without saving"),
      cancel_label: gettext("Keep editing")
    ]
  end

  attr(:id, :string, required: true)
  attr(:armed, :boolean, required: true, doc: "whether something is typed and not saved")

  @doc "What holds a link and a closing tab while `armed`."
  @spec guard(map()) :: Phoenix.LiveView.Rendered.t()
  def guard(assigns) do
    ~H"""
    <span id={@id} phx-hook="PbLeaveGuard" data-armed={to_string(@armed)} class="hidden" />
    """
  end

  attr(:id, :string, required: true)
  attr(:ui, :atom, required: true)
  attr(:on_leave, :any, required: true)
  attr(:on_stay, :any, required: true)

  @doc "The question of the grid's own Cancel."
  @spec window(map()) :: Phoenix.LiveView.Rendered.t()
  def window(assigns) do
    assigns = assign(assigns, words())

    ~H"""
    <.dynamic_component
      module={@ui}
      function={:question}
      id={@id}
      title={@title}
      body={@body}
      tone={@tone}
      confirm_label={@confirm_label}
      cancel_label={@cancel_label}
      on_confirm={@on_leave}
      on_cancel={@on_stay}
    />
    """
  end
end
