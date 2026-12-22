# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.EmailAtTest do
  use MishkaCommerce.Test.SegmentFieldCase,
    plugin: MishkaCommerce.Test.Kinds.EmailAt,
    op: "at",
    value: "example.com",
    async: true

  import MishkaCommerce.Test.World

  import MishkaCommerce.Test.Buyers

  alias MishkaCommerce.Buyers.Segments
  alias MishkaCommerce.Test.Kinds.EmailAt

  defmodule Broken do
    @moduledoc false
    use MishkaCommerce.Plugin.SegmentField,
      key: "test.broken",
      label: "Broken",
      summary: "Raises whatever it is asked."

    import Ash.Expr

    @impl true
    def asks(_site_id),
      do: %{kind: :none, ops: [{"raises", "raises"}, {"asks nothing there is", "wrong"}]}

    @impl true
    def holds("wrong", _value, _site_id), do: expr(no_such_field == 1)
    def holds(_op, _value, _site_id), do: raise("no")
  end

  test "it finds who it means, and nobody once it is off or raises" do
    world =
      world()
      |> store(:kiln)
      |> plug_in(EmailAt)
      |> plug_in(Broken)
      |> customer(:mara, email: "mara@studio.example")
      |> customer(:finn)

    count = fn world, field, op ->
      Segments.count(
        [%{"field" => field, "op" => op, "value" => "studio.example"}],
        site_id(world)
      ).now
    end

    assert count.(world, "test.email_at", "at") == 1
    assert count.(world, "test.broken", "raises") == 0
    assert count.(world, "test.broken", "wrong") == 0
    assert world |> switch("test.email_at", false) |> count.("test.email_at", "at") == 0
  end
end
