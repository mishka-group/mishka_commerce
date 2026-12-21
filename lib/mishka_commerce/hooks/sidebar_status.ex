# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.SidebarStatus do
  @moduledoc """
  Commerce's line in the card at the bottom of the sidebar (`"sidebar:status"`,
  `MishkaCmsCore.Layouts.SidebarStatus`): that the store on screen is paused, so nobody can buy, with a
  link to its settings. A master on All stores is told nothing: no page is about one store.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "sidebar:status", initial: %{priority: 60}

  alias MishkaCmsCore.Layouts.SidebarStatus
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Permissions

  @impl true
  def call(%{current_user: %{site_id: site_id} = user} = data) when is_binary(site_id) do
    case Settings.permitted?(%{permission: Permissions.names(:settings)}, user) do
      true -> {:reply, %{data | lines: data.lines ++ lines(site_id, user), checked: true}}
      false -> {:reply, data}
    end
  end

  def call(data), do: {:reply, data}

  defp lines(site_id, user) do
    case SidebarStatus.cached({site_id, "commerce.state"}, fn -> state(site_id, user) end) do
      :paused ->
        [
          %{
            id: "commerce-paused",
            level: :info,
            label: gettext("The store is paused"),
            link: "/admin/dashboard/commerce/settings",
            permission: Permissions.names(:settings),
            site_id: site_id
          }
        ]

      _selling_or_none ->
        []
    end
  end

  defp state(site_id, user) do
    case MishkaCommerce.public_store_profile(
           tenant: site_id,
           actor: user,
           not_found_error?: false
         ) do
      {:ok, %{state: state}} -> state
      _none -> nil
    end
  end
end
