# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TestHosts do
  @moduledoc """
  Where the hosts of a test lead, in place of the DNS: a public address, until the test says another (`leads/2`). A host is the
  test's own, so each makes a new one with `new/0`.
  """

  @public {93, 184, 216, 34}

  @spec new() :: String.t()
  def new, do: "hooks-#{System.unique_integer([:positive])}.example.com"

  @spec leads(String.t(), :inet.ip_address()) :: :ok
  def leads(host, address), do: :persistent_term.put({__MODULE__, host}, address)

  @spec resolve(String.t()) :: {:ok, [:inet.ip_address()]}
  def resolve(host), do: {:ok, [:persistent_term.get({__MODULE__, host}, @public)]}
end
