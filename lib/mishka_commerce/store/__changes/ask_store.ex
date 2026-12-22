# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Changes.AskStore do
  @moduledoc """
  Asks the store's plugins before it is paused (`commerce:store:before_pause`, payload `%{store: profile}`). A
  refusal, and a plugin that fails, stops it with the plugin's sentence. It asks before the transaction opens,
  since a plugin has a connection of its own (`MishkaCommerce.PluginRun`), and not at all when the store cannot
  be paused.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.{Events, PluginRun}

  @impl true
  def init(opts) do
    case opts[:question] do
      :before_pause -> {:ok, opts}
      _unknown -> {:error, "AskStore needs the :question to ask"}
    end
  end

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn
      %{valid?: false} = changeset -> changeset
      %{data: profile} = changeset -> asked(changeset, profile)
    end)
  end

  defp asked(changeset, profile) do
    case PluginRun.ask(Events.store_before_pause(), %{store: profile}, profile.site_id) do
      {:ok, _payload} ->
        changeset

      {:refuse, sentence} ->
        error = InvalidChanges.exception(fields: [:state], message: sentence)
        Changeset.add_error(changeset, error)
    end
  end
end
