# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.Happened do
  @moduledoc """
  Writes what an action did into the history of the order (`MishkaCommerce.Orders.OrderEvent`), in the transaction of the
  action:

      change {Happened, kind: :hold}

  Who did it is the actor when they are of the store's staff, and the system otherwise. The words of a hold and of an end are
  kept with it, and so are the facts an earlier change left on the order as `:facts` of its metadata. `write/3` is for an action that says more.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Orders.OrderEvent

  @impl true
  def change(changeset, opts, %{actor: actor}) do
    Changeset.after_action(changeset, fn changeset, order ->
      with {:ok, _event} <-
             write(
               order,
               opts[:kind],
               Map.merge(done_by(actor), %{words: words(changeset), facts: facts(order)})
             ),
           do: {:ok, order}
    end)
  end

  @doc "One more line of the history of `order`."
  @spec write(struct(), atom(), map()) :: {:ok, struct()} | {:error, term()}
  def write(%{id: id, site_id: site_id, test: test} = order, kind, about) do
    at = Map.get(about, :at, DateTime.utc_now())

    given =
      Map.merge(
        %{
          order_id: id,
          kind: kind,
          test: test,
          at: at,
          step_key: order.step_key,
          age_seconds: max(DateTime.diff(at, order.placed_at), 0)
        },
        about
      )

    OrderEvent
    |> Changeset.for_create(:system_write, given, tenant: site_id, authorize?: false)
    |> Ash.create()
  end

  @doc "Who did it, as the history keeps them."
  @spec done_by(map() | nil) :: %{by: atom(), actor_id: String.t() | nil}
  def done_by(%{id: id}) when is_binary(id), do: %{by: :person, actor_id: id}
  def done_by(_nobody), do: %{by: :system, actor_id: nil}

  defp facts(%{__metadata__: metadata}), do: Map.get(metadata, :facts, %{})

  defp words(%{action: %{name: :hold}} = changeset),
    do: Changeset.get_attribute(changeset, :hold_reason)

  defp words(%{action: %{name: :cancel}} = changeset),
    do: Changeset.get_attribute(changeset, :end_reason)

  defp words(_changeset), do: nil
end
