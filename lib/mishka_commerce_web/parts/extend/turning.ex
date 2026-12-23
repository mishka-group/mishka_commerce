# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.Turning do
  @moduledoc """
  A plugin turned on or off for a store, from Extend and from its own page: as the person who pressed, said in a toast with an
  Undo, whose press reaches the page as `{:toast_undo, {:plugin, id, site_id, on?}}` and is handed back to `turn/5`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Extend.Installed
  alias MishkaCommerce.Plugins
  alias MishkaCommerceWeb.Shared.{Refusal, StoreName}
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.Socket

  @doc "Turns the plugin `id` on or off in the store, ends in the page's own `refresh`, and says how it went."
  @spec turn(Socket.t(), String.t(), String.t(), boolean(), (Socket.t() -> Socket.t())) ::
          Socket.t()
  def turn(%{assigns: %{current_user: actor}} = socket, id, site_id, on?, refresh) do
    with {:ok, %{switch: true, started: true} = plugin} <- Installed.fetch(id),
         {:ok, _on?} <- Plugins.switch(actor, id, on?, site_id) do
      socket
      |> refresh.()
      |> Toast.push(:ok, said(on?, plugin: plugin.name, store: StoreName.of(site_id)),
        undo: {:plugin, id, site_id, not on?}
      )
    else
      {:ok, _no_switch} -> failed(socket, refresh, gettext("This plugin has no switch."))
      :error -> failed(socket, refresh, gettext("This plugin is not installed any more."))
      {:error, "" <> sentence} -> failed(socket, refresh, sentence)
      {:error, error} -> failed(socket, refresh, Refusal.sentence(error))
    end
  end

  defp failed(socket, refresh, sentence),
    do: socket |> refresh.() |> Toast.push(:error, sentence)

  defp said(true, names), do: gettext("In {$store}, {$plugin} is on now.", names)

  defp said(false, names),
    do:
      gettext(
        "In {$store}, {$plugin} is off now. Its parts are gone there, its settings are kept.",
        names
      )
end
