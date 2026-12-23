# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.SendingBackTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Pay, only: [connection: 1, minor: 1]
  import MishkaCommerce.Test.Shop

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Test.Provider

  setup do
    world = shop()
    provider = Provider.start()
    Provider.set(provider, closes: false)
    cart = Ecto.UUID.generate()
    old = opened(world, %{cart_id: cart})
    _new = opened(world, %{cart_id: cart, cart_version: "v2", attempt: 2})
    payment = paid(world, provider, old)
    %{world: world, provider: provider, id: payment.provider_id}
  end

  defp decided(%{world: world, id: id}) do
    {:ok, payment} = Pay.give_back(row(world, id), as(world))
    payment
  end

  defp run(%{world: world, id: id}) do
    drive(row(world, id))
    row(world, id)
  end

  defp back(%{provider: provider, id: id}) do
    %{payments: payments, refunds: refunds} = Provider.now(provider)
    {payments[id][:refunded] || 0, length(refunds)}
  end

  test "a press asks no provider, and the job sends it", now do
    Provider.set(now.provider, down: true)
    assert %{given_back_at: %DateTime{}, drive_at: %DateTime{}, status: :paid} = decided(now)
    assert back(now) == {0, 0}
    assert {:error, _decided} = Pay.accept(row(now.world, now.id), as(now.world))

    Provider.set(now.provider, down: false)
    assert %{status: :refunded, give_back_trouble: nil, drive_at: nil} = run(now)
    assert back(now) == {5000, 1}
    assert needs_you(now.world) == []
  end

  test "a press starts the job at once", now do
    decided(now)
    id = row(now.world, now.id).id

    assert Enum.any?(
             MishkaCommerce.Repo.all(Oban.Job),
             &(&1.worker =~ "Payment.DriveWorker" and &1.args["primary_key"] == %{"id" => id})
           )
  end

  test "one that is asked of no use stays, says so, and is one refund in the end", now do
    decided(now)
    Provider.set(now.provider, down: true)

    for tries <- 1..2 do
      assert %{give_back_trouble: :busy, drive_tries: ^tries, drive_at: %DateTime{} = at} =
               run(now)

      assert DateTime.after?(at, DateTime.utc_now())
    end

    assert [_still_there] = needs_you(now.world)
    Provider.set(now.provider, down: false)
    assert %{status: :refunded, give_back_trouble: nil} = run(now)
    assert back(now) == {5000, 1}
  end

  test "a refund whose answer was lost is found, and not sent again", now do
    decided(now)
    Provider.set(now.provider, down: {:lost, "refunds"})
    run(now)
    assert back(now) == {5000, 1}
    Provider.set(now.provider, down: false)
    assert %{status: :refunded, give_back_trouble: nil} = run(now)
    assert back(now) == {5000, 1}
  end

  test "a certain no is written on it, is not tried again, and a person has it tried once more",
       now do
    decided(now)
    Provider.set(now.provider, says: {"refunds", 402})
    assert %{give_back_trouble: trouble, drive_at: nil} = run(now)
    assert trouble in [:declined, :refused]

    Provider.set(now.provider, says: nil)
    assert %{give_back_trouble: ^trouble} = run(now)
    assert back(now) == {0, 0}
    assert {:error, _decided} = Pay.accept(row(now.world, now.id), as(now.world))

    by = decided(now).given_back_by_id
    another = person(now.world, :second_owner, ["admin:dashboard:commerce:*"])
    assert %{given_back_by_id: ^by} = decided(%{now | world: another})
    assert %{status: :refunded, give_back_trouble: nil} = run(now)
    assert back(now) == {5000, 1}
  end

  test "keys that are gone are named, whatever the provider would say", now do
    decided(now)
    kept = connection(now.world)

    MishkaCommerce.Repo.query!(
      "UPDATE mishka_commerce_pay_connections SET live_keys = '{}' WHERE id = $1",
      [Ecto.UUID.dump!(kept.id)]
    )

    assert %{give_back_trouble: :keys, drive_at: nil} = run(now)
    assert %{given_back_at: %DateTime{}} = row(now.world, now.id)
  end

  test "a payment its provider cannot have waits for a person, and is not asked for ever", now do
    decided(now)

    MishkaCommerce.Repo.query!(
      "UPDATE mishka_commerce_payments SET provider_id = 'no-id-of-stripe' WHERE provider_id = $1",
      [now.id]
    )

    assert %{give_back_trouble: :wrong, drive_at: nil} = run(%{now | id: "no-id-of-stripe"})
  end

  test "money that is only held is let go, also when the answer was lost", now do
    Provider.put(now.provider, :payments, now.id, %{"status" => "requires_capture"})
    Provider.tell(now.world, now.provider, now.id)
    assert %{status: :authorized} = row(now.world, now.id)
    decided(now)
    Provider.set(now.provider, down: {:lost, "cancel"})
    assert %{status: :canceled, give_back_trouble: nil} = run(now)
    assert back(now) == {0, 0}
  end

  test "needs the permission to give money back beside the one of the payments", now do
    for {name, names, may?} <- [
          {:keeper, ["admin:dashboard:commerce:payment"], false},
          {:returner, ["admin:dashboard:commerce:refund"], false},
          {:both, ["admin:dashboard:commerce:payment", "admin:dashboard:commerce:refund"], true}
        ] do
      world = person(now.world, name, names)

      case Pay.give_back(row(now.world, now.id), as(world)) do
        {:ok, _decided} -> assert may?, inspect(name)
        {:error, %Ash.Error.Forbidden{}} -> refute may?, inspect(name)
      end
    end

    for role <- [:bookkeeper, :support, :shop_manager, :packer] do
      world = person(now.world, role)
      assert {:error, %Ash.Error.Forbidden{}} = Pay.give_back(row(now.world, now.id), as(world))
    end
  end

  describe "a refund that is sent again after its answer was lost" do
    defp lost(now, minor) do
      payment = row(now.world, now.id)
      Provider.set(now.provider, down: {:lost, "refunds"})
      assert {:error, _sentence} = Pay.refund(payment, minor, reference: "r-1")
      Provider.set(now.provider, down: false)
      payment
    end

    test "is the one the provider made, whole or in part", now do
      payment = lost(now, usd(3000))
      assert back(now) == {3000, 1}
      assert {:ok, %{id: "re_" <> _}} = Pay.refund(payment, usd(3000), reference: "r-1")
      assert back(now) == {3000, 1}

      # The rest, whole.
      Provider.set(now.provider, down: {:lost, "refunds"})
      assert {:error, _sentence} = Pay.refund(payment, :all, reference: "r-2")
      Provider.set(now.provider, down: false)
      assert {:ok, %{id: "re_" <> _}} = Pay.refund(payment, :all, reference: "r-2")
      assert back(now) == {5000, 2}
    end

    test "is not called refused while nobody can read the payment", now do
      payment = lost(now, usd(3000))
      Provider.set(now.provider, down: true)
      assert {:error, _sentence} = Pay.refund(payment, usd(3000), reference: "r-1")
      assert minor(MishkaCommerce.Pay.GoingBack.asked(row(now.world, now.id))) == 3000
    end

    test "is not mistaken for one that somebody made at the provider's own page", now do
      payment = row(now.world, now.id)

      Provider.put(now.provider, :payments, now.id, %{
        "latest_charge" => %{"object" => "charge", "id" => "ch_1", "amount_refunded" => 4000},
        refunded: 4000
      })

      assert {:error, _refused} = Pay.refund(payment, usd(3000), reference: "r-1")
      assert minor(MishkaCommerce.Pay.GoingBack.asked(row(now.world, now.id))) == 0
      assert back(now) == {4000, 0}
    end
  end
end
