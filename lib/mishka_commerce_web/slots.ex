# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Slots do
  @moduledoc """
  The places of a page a plugin fills, by their names (`MishkaCommerce.Events.places/0`):

      <Slots.place name={Events.order_side()} user={@current_user} record={@order} />

  A place with no part draws nothing, so a page looks the same with no plugin in. A part is drawn only
  for a person who holds its permissions, on a store its plugin is on for
  (`MishkaCmsCoreWeb.Live.Admin.PageParts`, `MishkaCommerce.Slot`).
  """

  use Phoenix.Component

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerce.Events
  alias MishkaCommerceWeb.Components

  @doc """
  The parts of the place `name` that `user` sees, each a `PageParts.Part`. `about` is what else the
  page knows, given to the parts with the actor and the store.
  """
  @spec parts(String.t(), map(), map()) :: [struct()]
  def parts(name, user, about \\ %{}) do
    {:ok, %{page: page, kind: kind, area: area}} = Events.place(name)

    page
    |> PageParts.all(kind, context(user, about))
    |> Enum.filter(&(is_nil(area) or &1.area == area))
  end

  @doc "What a part is told: who looks, at which store, and what else the page knows."
  @spec context(map(), map()) :: map()
  def context(user, about \\ %{}),
    do: Map.merge(about, %{actor: user, site_id: Map.get(user, :site_id)})

  @doc "The words of a part, in the reader's language."
  @spec label(struct()) :: String.t()
  def label(part), do: Gettext.dgettext(MishkaCmsCore.Gettext, "default", part.label)

  @doc """
  Runs the action `key` of the place `name` on `socket`, for a page's `handle_event/3`. A key no part
  has, as one of a plugin turned off since, leaves the socket as it is.
  """
  @spec handle(String.t(), String.t(), Phoenix.LiveView.Socket.t(), map()) ::
          Phoenix.LiveView.Socket.t()
  def handle(name, key, %{assigns: assigns} = socket, params \\ %{}) do
    user = assigns[:user] || assigns.current_user
    name |> parts(user) |> PageParts.handle(key, socket, params)
  end

  @doc "Draws the parts of the place `name`, in their order."
  attr(:name, :string, required: true)
  attr(:user, :any, required: true)
  attr(:record, :any, default: nil)
  attr(:about, :map, default: %{})

  @spec place(map()) :: Phoenix.LiveView.Rendered.t()
  def place(assigns) do
    assigns =
      assign(assigns,
        parts: parts(assigns.name, assigns.user, assigns.about),
        context: context(assigns.user, assigns.about)
      )

    ~H"""
    <PageParts.part
      :for={part <- @parts}
      part={part}
      id={"#{String.replace(@name, ":", "-")}-#{part.key}"}
      record={@record}
      context={@context}
    />
    """
  end

  @doc """
  Draws the parts of a place of buttons (`:header_action`): a part with a look of its own as it is, and any other as a button
  with its label and icon, whose press sends the page `"commerce_part"` with the part's `key`. The page answers it with
  `handle/4`.
  """
  attr(:name, :string, required: true)
  attr(:user, :any, required: true)
  attr(:record, :any, default: nil)
  attr(:about, :map, default: %{})

  @spec actions(map()) :: Phoenix.LiveView.Rendered.t()
  def actions(assigns) do
    assigns =
      assign(assigns,
        parts: parts(assigns.name, assigns.user, assigns.about),
        context: context(assigns.user, assigns.about)
      )

    ~H"""
    <%= for part <- @parts do %>
      <PageParts.part
        :if={part.component || part.render}
        part={part}
        id={"#{String.replace(@name, ":", "-")}-#{part.key}"}
        record={@record}
        context={@context}
      />
      <Components.action_button
        :if={!(part.component || part.render)}
        icon={part.icon}
        phx-click="commerce_part"
        phx-value-key={part.key}
        data-testid={"commerce-part-#{part.key}"}
      >
        {label(part)}
      </Components.action_button>
    <% end %>
    """
  end
end
