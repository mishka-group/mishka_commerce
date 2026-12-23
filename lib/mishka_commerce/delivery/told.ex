# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Told do
  @moduledoc """
  What the shop tells a visitor about the delivery (`MishkaCommerce.Delivery.promise/1`), kept in memory for each store, since
  every product page asks for it and it changes a few times a year.

  It is dropped as soon as a zone, a rate or the store itself is changed, on every node (`MishkaCommerce.Topics`, `shipping`
  and `store`), and in any case after ten minutes. A read that began before a change keeps nothing: each store has a count of its
  changes, and an answer is good only for the count it was read under.
  """

  use GenServer

  alias MishkaCommerce.Topics

  @table __MODULE__
  @seconds 600

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @doc "What is kept for the store, or what `read` says, which is kept."
  @spec of(String.t(), (-> told)) :: told when told: map()
  def of(site_id, read) do
    changes = changes(site_id)
    now = System.monotonic_time(:second)

    case :ets.lookup(@table, site_id) do
      [{^site_id, ^changes, until, told}] when until > now ->
        told

      _not_kept_or_old ->
        told = read.()
        :ets.insert(@table, {site_id, changes, now + @seconds, told})
        told
    end
  end

  defp changes(site_id), do: :ets.lookup_element(@table, {:changes, site_id}, 2, 0)

  @impl true
  def init(nil) do
    :ets.new(@table, [:named_table, :public, read_concurrency: true])
    :ok = Topics.subscribe(["shipping", "store"], nil)
    {:ok, nil}
  end

  @impl true
  def handle_info({:commerce, _area, _moment, %{site_id: site_id}}, state)
      when is_binary(site_id) do
    :ets.update_counter(@table, {:changes, site_id}, 1, {{:changes, site_id}, 0})
    :ets.delete(@table, site_id)
    {:noreply, state}
  end

  def handle_info(_of_no_store, state), do: {:noreply, state}
end
