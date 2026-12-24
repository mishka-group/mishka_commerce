# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.SenderTest do
  # Not async: the core keeps the settings of the whole node in one cache.
  use MishkaCommerce.Test.Case, async: false

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCommerce.Mail.Sender
  alias MishkaCommerce.Test

  @mailer ["admin:dashboard:setting"]
  @sender %{name: "Kiln", address: "shop@example.com", reply: "us@example.com"}

  setup do
    %{store: world() |> store(:kiln) |> store()}
  end

  test "an admin of the site who holds its settings may, and what they write stands", %{
    store: store
  } do
    keeper = Test.actor(store, @mailer)
    assert Sender.allowed?(keeper, store.site.id)
    assert :ok = Sender.put(keeper, store.site.id, @sender)
    assert Sender.of(store.site.id) == @sender
  end

  test "a master may, also while acting in the store", %{store: store} do
    master = Test.actor(store, :master)
    assert Sender.allowed?(master, store.site.id)
    assert Sender.allowed?(AdminSite.acting(master, store.site.id), store.site.id)
  end

  test "nobody, an admin without the settings and one of another store may not", %{store: store} do
    other = world() |> store(:mill) |> store()
    refute Sender.allowed?(nil, store.site.id)
    refute Sender.allowed?(Test.actor(store, ["admin:dashboard:commerce:*"]), store.site.id)
    refute Sender.allowed?(Test.actor(other, @mailer), store.site.id)
  end
end
