# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.Happened do
  @moduledoc """
  Writes what an action did into the customer's history (`MishkaCommerce.Buyers.CustomerEvent`), in the
  transaction of the action:

      change {Happened, kind: :blocked}

  On a row of a customer's, such as a note, it is the history of that customer. The person who did it is the
  actor, when they are of the store's staff: a buyer's own act (`my_…`) names nobody.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.{Customer, CustomerEvent}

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
      with {:ok, _written} <-
             write(row, opts[:kind], opts[:facts] || %{}, staff(changeset, context)),
           do: {:ok, row}
    end)
  end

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
