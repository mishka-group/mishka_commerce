# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Samples do
  @moduledoc """
  The customers of a sample store (`MishkaCommerce.Dev.Samples`), with their address, tags, tax number and
  store credit, each made through the buyers' own actions as the store's owner.

  A customer is known again by their email. One with the tag "Newsletter" said yes to emails. They are dated
  back to when the design says they came; what happened to them is dated by the seed's own day.
  """

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Buyers.{Customer, StoreCredit}
  alias MishkaCommerce.Dev.{Sample, Samples}

  @doc "Makes the customers the store has not yet."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{} = sample),
    do: Samples.fill(sample, "customers", Customer, {"email", :email}, &make(&1, sample))

  defp make(row, %{site_id: site_id, actor: actor} = sample) do
    opts = [tenant: site_id, actor: actor]
    [first | more] = if row["tags"] == [], do: [nil], else: row["tags"]

    customer =
      Customer
      |> Changeset.for_create(
        :create,
        %{
          name: row["name"],
          local_name: row["local_name"],
          email: row["email"],
          tag: first,
          agreed: "Newsletter" in row["tags"]
        },
        opts
      )
      |> Changeset.force_change_attribute(
        :inserted_at,
        Samples.ago(sample, row["since_days"], :day)
      )
      |> Ash.create!()

    MishkaCommerce.add_address!(customer.id, address(row), opts)

    more
    |> Enum.reduce(customer, &MishkaCommerce.tag_customer!(&2, &1, opts))
    |> tax(row["tax_number"], opts)

    Enum.each(row["credit"], &credit(&1, customer, sample, opts))
  end

  defp address(%{"address" => address, "name" => name}) do
    address
    |> Map.take(["line1", "city", "region", "postcode", "country"])
    |> Map.merge(%{"name" => name, "default_ship" => true, "default_bill" => true})
  end

  defp tax(customer, nil, _opts), do: customer

  defp tax(customer, number, opts),
    do: MishkaCommerce.set_customer_tax_number!(customer, number, opts)

  defp credit(row, customer, sample, opts) do
    StoreCredit
    |> Changeset.for_create(
      :by_hand,
      %{
        customer_id: customer.id,
        way: :add,
        amount: Amount.of(sample.store.currency, row["amount"]),
        source: row["kind"],
        reason: row["reason"]
      },
      opts
    )
    |> Changeset.force_change_attribute(:inserted_at, Samples.ago(sample, row["days_ago"], :day))
    |> Ash.create!()
  end
end
