# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Kept do
  @moduledoc """
  What every page of the shop asks and few things change, kept in the memory of the node for some minutes: the options
  a store's products have. It is dropped on every node when a product or the store changes (`MishkaCommerce.Topics`), and the
  feeds of the store are told then (`MishkaCommerce.Storefront.Tally.changed/1`).

  It hears too when a site takes another language, and the words of the shop get their rows in it then
  (`MishkaCommerce.Storefront.Words.follow/1`), unless `speak: false` is in its config.
  """

  use GenServer

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.PluginRun
  alias MishkaCommerce.Storefront.{Tally, Words}
  alias MishkaCommerce.Topics

  @table __MODULE__
  @seconds 300

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "What is kept of the store under `name`, or what `read` answers, which is kept."
  @spec of(String.t(), atom(), (-> kept)) :: kept when kept: term()
  def of(site_id, name, read) do
    now = System.monotonic_time(:second)

    case :ets.lookup(@table, {site_id, name}) do
      [{_key, until, kept}] when until > now -> kept
      _none_or_old -> tap(read.(), &:ets.insert(@table, {{site_id, name}, now + @seconds, &1}))
    end
  end

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :public, read_concurrency: true])
    :ok = Topics.subscribe(["products", "store", "fields"], nil)
    :ok = Phoenix.PubSub.subscribe(MishkaCmsCore.PubSub, Languages.topic())
    {:ok, nil}
  end

  @impl true
  def handle_info({:commerce, _area, _moment, %{site_id: site_id}}, state)
      when is_binary(site_id) do
    :ets.match_delete(@table, {{site_id, :_}, :_, :_})
    Tally.changed(site_id)
    {:noreply, state}
  end

  def handle_info({:site_languages_changed, site_id}, state) do
    if Application.get_env(:mishka_commerce, __MODULE__, [])[:speak] != false,
      do: Task.Supervisor.start_child(PluginRun.supervisor(), Words, :follow, [site_id])

    {:noreply, state}
  end

  def handle_info(_of_no_store, state), do: {:noreply, state}
end
