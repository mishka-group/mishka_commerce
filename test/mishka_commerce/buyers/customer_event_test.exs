# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.CustomerEventTest do
  use MishkaCommerce.DataCase, async: true

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Changes.Happened
  alias MishkaCommerce.Buyers.CustomerEvent
  alias MishkaCommerce.Test

  setup do
    store = Test.store()
    owner = Test.actor(store, :owner)
    opts = [tenant: store.site.id, actor: owner]
    email = "mara.voss@example.com"
    %{mara: MishkaCommerce.create_customer!(%{name: "Mara Voss", email: email}, opts)}
  end

  defp write(customer, kind, facts), do: Happened.write(customer, kind, facts, nil)

  defp read(%{id: id, site_id: site_id}),
    do: Ash.get!(CustomerEvent, id, tenant: site_id, authorize?: false)

  test "what a line is about is read back as it was written, with text keys", %{mara: mara} do
    given = %{"amount" => %{"amount" => "12.50", "currency" => "EUR"}, "source" => "gift"}
    assert {:ok, event} = write(mara, :credit_given, given)
    assert Map.take(read(event).facts, Map.keys(given)) == given
  end

  test "a word of a customer's under another name is not kept", %{mara: mara} do
    assert {:error, %Ash.Error.Invalid{}} = write(mara, :changed, %{"email" => mara.email})
    assert {:error, %Ash.Error.Invalid{}} = write(mara, :address, %{"did" => mara.name})
  end

  test "a line that goes to the one who stays keeps what it was about", %{mara: mara} do
    {:ok, event} = write(mara, :tagged, %{"tag" => "Studio"})
    opts = [tenant: mara.site_id, authorize?: false]
    other = %{name: "Kai Lind", email: "kai.lind@example.com"}
    kai = MishkaCommerce.create_customer!(other, opts)

    event
    |> Changeset.for_update(:system_move, %{customer_id: kai.id}, opts)
    |> Ash.update!()

    assert %{customer_id: customer_id, facts: %{"tag" => "Studio"}} = read(event)
    assert customer_id == kai.id
  end
end
