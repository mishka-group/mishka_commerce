# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Helpers.EventLock do
  @moduledoc """
  The advisory lock AshEvents takes while it writes an event: one for each store, and the default one
  for an action that runs under no tenant, which AshEvents' own generator refuses.
  """

  use AshEvents.AdvisoryLockKeyGenerator

  alias AshEvents.AdvisoryLockKeyGenerator.Default

  @impl true
  def generate_key!(%{tenant: nil}, default), do: default
  def generate_key!(changeset, default), do: Default.generate_key!(changeset, default)
end
