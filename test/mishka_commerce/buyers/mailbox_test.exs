# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.MailboxTest do
  @moduledoc "An address a person writes in two ways is one mailbox, wherever Commerce keeps or compares it."

  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Buyers

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Buyers.{Customer, Spellings}
  alias MishkaCommerce.Hooks.Doctor
  alias MishkaCommerce.Repo
  alias MishkaCommerce.Store.{Mailbox, Mailboxes}

  @typed "Ann@Bücher.example"
  @kept "ann@xn--bcher-kva.example"

  defp shop, do: world() |> store(:kiln) |> person(:owner)

  defp spelled(world, name, email) do
    Repo.query!("UPDATE mishka_commerce_customers SET email = $1 WHERE id = $2", [
      email,
      Ecto.UUID.dump!(thing(world, name).id)
    ])

    world
  end

  defp old_box(world, email, stopped_at) do
    Ash.Seed.seed!(Mailbox, %{
      site_id: site_id(world),
      address_hash: :crypto.hash(:sha256, email),
      key: Ash.UUID.generate(),
      stopped_at: stopped_at
    })
  end

  test "a checkout finds the customer under either" do
    id = site_id(shop())
    assert {:ok, %{email: @kept} = made} = Buyers.enter(%{email: @typed, name: "Ann"}, id)
    assert {:ok, %{id: again}} = Buyers.enter(%{email: @kept}, id)
    assert again == made.id
    assert {:ok, %{id: ^again}} = Buyers.enter(%{email: " ann@BÜCHER.example "}, id)
  end

  test "the staff cannot add the same person twice, and a blocked one stays blocked" do
    world = shop() |> customer(:ann, email: @typed)
    assert thing(world, :ann).email == @kept

    world
    |> act("adds", &MishkaCommerce.create_customer(%{name: "Ann", email: @kept}, as(&1)))
    |> assert_refused("is the email of a customer you have already")

    MishkaCommerce.block_customer!(thing(world, :ann), "Never pays", as(world))
    assert Buyers.blocked?(%{email: @typed}, site_id(world))
  end

  test "an address that cannot be written another way is kept as it is" do
    assert {:ok, %{email: "müller@bücher.example"}} =
             Buyers.enter(%{email: "Müller@bücher.example"}, site_id(shop()))
  end

  test "who stopped the emails under one gets none under the other" do
    world = shop()
    id = site_id(world)
    :ok = @typed |> Mailboxes.key(id) |> Mailboxes.stop(id)
    assert Mailboxes.quiet?(@kept, id)
    :ok = @kept |> Mailboxes.key(id) |> Mailboxes.allow(id)
    refute Mailboxes.quiet?(@typed, id)
  end

  test "a stop of before is kept, and its owner can end it" do
    world = shop()
    id = site_id(world)
    old_box(world, "ann@bücher.example", DateTime.utc_now())
    assert Mailboxes.quiet?(@kept, id)
    key = Mailboxes.key(@kept, id)
    assert Mailboxes.quiet?(@typed, id)
    assert [%{key: ^key}] = Ash.read!(Mailbox, tenant: id, authorize?: false)
    :ok = Mailboxes.allow(key, id)
    refute Mailboxes.quiet?(@typed, id)
  end

  test "a stop of before is not lost where the other spelling has a row" do
    world = shop()
    id = site_id(world)
    old_box(world, @kept, nil)
    old_box(world, "ann@bücher.example", DateTime.utc_now())
    assert Mailboxes.open(@typed, id).stopped_at
    assert [_one] = Ash.read!(Mailbox, tenant: id, authorize?: false)
  end

  describe "the customers of before" do
    setup do
      world =
        shop()
        |> customer(:ann, name: "Ann")
        |> customer(:one, name: "Jo", email: "jo@xn--bcher-kva.example")
        |> customer(:two, name: "Joe")
        |> spelled(:ann, "ann@bücher.example")
        |> spelled(:two, "jo@bücher.example")

      %{world: world}
    end

    test "are kept as the new ones are, and two of one mailbox stay two", %{world: world} do
      id = site_id(world)
      assert Spellings.mend(id) == 1
      assert known(world, :ann).email == @kept
      assert known(world, :two).email == "jo@bücher.example"
      assert known(world, :one).email == "jo@xn--bcher-kva.example"
      assert Spellings.mend(id) == 0
      :ok = Spellings.mend_all()
      assert [{%{name: "Joe"}, %{name: "Jo"}}] = Spellings.twins(id)
    end

    test "are shown in check and repair until they are merged", %{world: world} do
      id = site_id(world)
      {:reply, %{checks: checks}} = Doctor.call(%{app: :mishka_commerce, checks: []})
      %{run: run, repair: %{run: repair}} = Enum.find(checks, &(&1.id == "one_mailbox"))
      assert {:problems, [_one, _two]} = run.(id, nil)
      assert {:ok, _words} = repair.(id, nil, nil)
      assert {:problems, [%{text: text, repair: nil}]} = run.(id, nil)
      assert Localized.unmark(text) =~ "Joe and Jo"

      [{two, one}] = Spellings.twins(id)
      MishkaCommerce.merge_customer!(one, two.id, as(world))
      assert run.(id, nil) == :ok
    end

    test "nobody but the system writes a spelling", %{world: world} do
      assert {:error, _refused} =
               Ash.update(thing(world, :ann), %{email: "x@y.example"}, [
                 {:action, :system_respell} | as(world)
               ])

      assert %Customer{} = known(world, :ann)
    end
  end
end
