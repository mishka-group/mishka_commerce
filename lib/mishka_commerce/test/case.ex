# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Case do
  @moduledoc """
  The case of a test that reads as one pipe over a world:

      defmodule MyShop.RenameTest do
        use MishkaCommerce.Test.Case, async: true

        test "a packer may not rename the store" do
          world()
          |> store(:kiln)
          |> person(:packer)
          |> act("renames the store", &rename(&1, "Clay Ltd"))
          |> assert_forbidden()
          |> person(:owner)
          |> act("renames the store", &rename(&1, "Clay Ltd"))
          |> assert_ok()
          |> assert_announced("store", :changed)
        end

        defp rename(world, name) do
          details = %{legal_name: name, address: "14 Clay Street"}
          MishkaCommerce.update_store_profile(profile(world), details, as(world))
        end
      end

  It opens the sandbox (`MishkaCmsCore.DataCase.setup_sandbox/1`) and imports
  `MishkaCommerce.Test.World`, `MishkaCommerce.Test.Assertions` and `MishkaCommerce.Test.Factory`. An
  area adds its own verbs as a module of plain functions that take a world and answer one, and its tests
  import it beside these.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import MishkaCommerce.Test.Assertions
      import MishkaCommerce.Test.Factory
      import MishkaCommerce.Test.World
    end
  end

  setup tags do
    MishkaCmsCore.DataCase.setup_sandbox(tags)
    :ok
  end
end
