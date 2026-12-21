# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceTest do
  use MishkaCommerce.DataCase, async: true

  test "every plugin the extension ships is supervised" do
    running =
      for {plugin, _pid, _type, _mods} <- Supervisor.which_children(MishkaCommerce.Supervisor),
          do: plugin

    assert Enum.sort(running) == Enum.sort(MishkaCommerce.Application.plugins())
  end

  test "a store's site is written through this extension's repo" do
    site = create_site!()

    assert {:ok, %{num_rows: 1}} =
             MishkaCommerce.Repo.query("SELECT 1 FROM sites WHERE id = $1", [
               Ecto.UUID.dump!(site.id)
             ])
  end
end
