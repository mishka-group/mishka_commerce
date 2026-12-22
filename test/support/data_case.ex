# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.DataCase do
  @moduledoc """
  Test case for anything that touches the database: the core's sandbox
  (`MishkaCmsCore.DataCase.setup_sandbox/1`, rolled back after each test), its helpers, and the
  sites, users and permissions of `MishkaCmsCore.Test.Factory`.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import MishkaCmsCore.DataCase
      import MishkaCmsCore.Test.Factory
    end
  end

  @doc """
  The rules of `MishkaCommerce.Test.Hooks.Rules` for the length of the test, which is not async: definitions are the
  whole node's. The core loads them as at a boot, and what it held before is put back.
  """
  @spec rules!() :: :ok
  def rules! do
    key = {MishkaCmsCore.Settings, :definitions}
    before = :persistent_term.get(key, {%{}, [], []})
    ExUnit.Callbacks.on_exit(fn -> :persistent_term.put(key, before) end)
    :ok = MishkaCommerce.Test.plug_in(MishkaCommerce.Test.Hooks.Rules)
    MishkaCmsCore.Settings.load_definitions()
    :ok
  end

  setup tags do
    MishkaCmsCore.DataCase.setup_sandbox(tags)
    :ok
  end
end
