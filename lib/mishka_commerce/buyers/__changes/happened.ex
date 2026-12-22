# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.Happened do
  @moduledoc """
  Writes what an action did into the customer's history (`MishkaCommerce.Buyers.CustomerEvent`), in the
  transaction of the action:

      change {Happened, kind: :blocked}

  What it was about is read off the action: the names of the fields a `:changed` changed, never what was in them,
  the tag of a `:tagged` or an `:untagged`, and whether an `:address` was added, changed or removed. `:facts` says
  more. A save that changed no field, and a tag that was there already, happened to nobody and writes nothing.

  On a row of a customer's, such as a note, it is the history of that customer. The person who did it is the
  actor, when they are of the store's staff: a buyer's own act (`my_…`) names nobody, and what the system or a
  plugin did with no actor says so in `facts["by"]`.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.{Customer, CustomerEvent}

  @fields [:name, :local_name, :email, :phone, :language]

  @impl true
  def init(opts) do
    case opts[:kind] in CustomerEvent.kinds() do
      true -> {:ok, opts}
      false -> {:error, "Happened needs a :kind of CustomerEvent"}
    end
  end

  @impl true
  def change(changeset, opts, context) do
    Changeset.after_action(changeset, fn changeset, row ->
      about = opts[:kind] |> about(changeset) |> by_itself(changeset, context)

      with {:ok, _written} <- told(row, opts, about, staff(changeset, context)), do: {:ok, row}
    end)
  end

  defp told(_row, _opts, :nothing, _actor_id), do: {:ok, nil}

  defp told(row, opts, about, actor_id),
    do: write(row, opts[:kind], Map.merge(about, opts[:facts] || %{}), actor_id)

  # So that a row that names nobody can say whether it was the system, or a colleague whose account is gone.
  defp by_itself(:nothing, _changeset, _context), do: :nothing

  defp by_itself(about, %{action: %{name: name}} = changeset, context) do
    case {Atom.to_string(name), staff(changeset, context)} do
      {"my_" <> _own, nil} -> about
      {_no_persons, nil} -> Map.put(about, "by", "system")
      {_a_persons, _id} -> about
    end
  end

  defp about(:changed, %{attributes: now, data: before}) do
    case for name <- @fields, changed?(now, before, name), do: to_string(name) do
      [] -> :nothing
      fields -> %{"fields" => fields}
    end
  end

  defp about(:tagged, %{attributes: %{tags: now}, data: %{tags: before}}), do: tag(now -- before)

  defp about(:untagged, %{attributes: %{tags: now}, data: %{tags: before}}),
    do: tag(before -- now)

  defp about(kind, _unchanged) when kind in [:tagged, :untagged], do: :nothing
  defp about(:address, %{action_type: :create}), do: %{"did" => "added"}
  defp about(:address, %{action_type: :update}), do: %{"did" => "changed"}
  defp about(:address, %{action_type: :destroy}), do: %{"did" => "removed"}
  defp about(_kind, _changeset), do: %{}

  defp changed?(now, before, name),
    do: is_map_key(now, name) and Map.get(now, name) != Map.get(before, name)

  defp tag([tag | _none]), do: %{"tag" => tag}
  defp tag([]), do: :nothing

  @doc "Writes one line of the history of the customer of `row`, a customer or a row of one."
  @spec write(struct(), atom(), map(), String.t() | nil) :: {:ok, struct()} | {:error, term()}
  def write(%{site_id: site_id} = row, kind, facts, actor_id) do
    CustomerEvent
    |> Changeset.for_create(
      :system_write,
      %{customer_id: customer_id(row), kind: kind, facts: facts, actor_id: actor_id},
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end

  @doc "The id of the staff's person who runs the action, nil for a buyer and for the system."
  @spec staff(Changeset.t(), map()) :: String.t() | nil
  def staff(%{action: %{name: name}}, %{actor: %{id: id}}) do
    case Atom.to_string(name) do
      "my_" <> _own -> nil
      "system_" <> _own -> nil
      _staffs -> id
    end
  end

  def staff(_changeset, _context), do: nil

  defp customer_id(%Customer{id: id}), do: id
  defp customer_id(%{customer_id: id}), do: id
end
