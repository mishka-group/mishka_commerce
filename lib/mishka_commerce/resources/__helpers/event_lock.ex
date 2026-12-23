# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Helpers.EventLock do
  @moduledoc """
  The advisory lock AshEvents takes while it writes an event: one for each store, and the default one
  for an action that runs under no tenant, which AshEvents' own generator refuses.

  It is kept until the transaction ends, and an action has it before it writes its own row. So an action that locks other
  rows before that calls `wait/2` first: the lock of the events, then the rows, is the order for all.
  """

  use AshEvents.AdvisoryLockKeyGenerator

  alias AshEvents.AdvisoryLockKeyGenerator.Default
  alias AshPostgres.DataLayer.Info

  @impl true
  def generate_key!(%{tenant: nil}, default), do: default
  def generate_key!(changeset, default), do: Default.generate_key!(changeset, default)

  @doc "Takes the lock of the events of a store now, in the transaction of the caller, for a `resource` of one store."
  @spec wait(Ash.Resource.t(), String.t()) :: :ok
  def wait(resource, "" <> _ = site_id) do
    key = Default.generate_key!(%{resource: resource, tenant: site_id}, nil)
    Info.repo(resource, :mutate).query!("SELECT pg_advisory_xact_lock($1, $2)", key)
    :ok
  end
end
