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

  setup tags do
    MishkaCmsCore.DataCase.setup_sandbox(tags)
    :ok
  end
end
