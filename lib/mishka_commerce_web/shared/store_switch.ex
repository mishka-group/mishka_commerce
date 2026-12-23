# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.StoreSwitch do
  @moduledoc """
  A setting of the store that is on or off, turned over from the page it belongs to:

      def handle_event("setting", %{"key" => key}, socket) when key in @switches,
        do: {:noreply, StoreSwitch.flip(socket, key, Delivery.Area, &refresh/1)}

  The settings are those an area declares (`c:MishkaCommerce.Area.settings/0`), whose words the row and the toast use. Who may
  save one is the setting's own permission.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Settings, as: Definitions
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.Shared.Refusal
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.Socket

  @doc "The words of the settings of `area`, by their keys."
  @spec rules(module()) :: %{String.t() => %{title: String.t(), help: String.t()}}
  def rules(area) do
    Map.new(area.settings(), fn %{key: key} = setting ->
      {key,
       %{title: Definitions.text(setting.label), help: Definitions.text(setting.description)}}
    end)
  end

  @doc """
  Turns the setting `key` of `area` over, in the store of the page's `site_id`, and says so.

  With `undo: fn on? -> what end` the toast has an Undo button: `what` is given to the page as
  `MishkaGervaz.Toast.push/4` says, and `on?` is what the setting is now.
  """
  @spec flip(Socket.t(), String.t(), module(), (Socket.t() -> Socket.t()), keyword()) ::
          Socket.t()
  def flip(socket, key, area, refresh, opts \\ []) do
    %{site_id: site_id, current_user: actor} = socket.assigns
    on? = not Settings.get(key, site_id)

    case Settings.put(actor, key, on?, site_id) do
      {:ok, _saved} ->
        said = [what: rules(area)[key].title]

        sentence =
          if on?,
            do: gettext("{$what}: on now.", said),
            else: gettext("{$what}: off now.", said)

        socket |> refresh.() |> Toast.push(:ok, sentence, undo(opts[:undo], on?))

      {:error, error} ->
        Toast.push(socket, :error, Refusal.sentence(error))
    end
  end

  defp undo(nil, _on?), do: []
  defp undo(what, on?), do: [undo: what.(on?)]
end
