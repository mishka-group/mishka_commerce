# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Changes.TellStore do
  @moduledoc """
  Tells, after commit, that a store was `event: :paused` or `:opened`: the sidebar of every open page, whose
  note says a paused store (`MishkaCommerce.Hooks.SidebarStatus`), and the plugins, with the payload
  `%{store: profile}`.
  """

  use Ash.Resource.Change

  alias MishkaCmsCore.Layouts.SidebarStatus
  alias MishkaCommerce.{Events, PluginRun}

  @impl true
  def init(opts) do
    case opts[:event] in [:paused, :opened] do
      true -> {:ok, opts}
      false -> {:error, "TellStore needs the :event that happened"}
    end
  end

  @impl true
  def change(changeset, opts, _context) do
    Ash.Changeset.after_transaction(changeset, fn _changeset, result ->
      with {:ok, profile} <- result do
        SidebarStatus.changed(profile.site_id)
        PluginRun.tell(event(opts[:event]), %{store: profile}, profile.site_id)
      end

      result
    end)
  end

  defp event(:paused), do: Events.store_paused()
  defp event(:opened), do: Events.store_opened()
end
