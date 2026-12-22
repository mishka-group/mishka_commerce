# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.SamplesTest do
  use MishkaCommerce.Test.Case, async: true

  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Dev.{Sample, Samples}

  # The store as the seed opens it, with no team and no setting of the node.
  defp filled(name) do
    world = world() |> store(name) |> person(:owner)

    sample = %Sample{
      site_id: site_id(world),
      store: Samples.store(to_string(name)),
      people: %{},
      actor: person(world),
      now: DateTime.utc_now(),
      progress: fn _line -> :ok end
    }

    {world, sample, Buyers.Samples.run(sample)}
  end

  for name <- [:kiln, :matcha, :dar] do
    test "#{name} has its customers of the design, by the real actions, once" do
      {world, sample, filled} = filled(unquote(name))
      rows = Samples.rows(sample, "customers")
      assert filled == %{made: length(rows), kept: 0}
      assert Buyers.Samples.run(sample) == %{made: 0, kept: length(rows)}

      load = [:city, :credit_minor, :takes_emails]
      customers = MishkaCommerce.list_customers!([load: load] ++ as(world))
      by_email = Map.new(customers, &{&1.email, &1})

      for row <- rows do
        customer = by_email[row["email"]]
        assert customer.name == row["name"]
        assert customer.tags == row["tags"]
        assert customer.city == row["address"]["city"]
        assert customer.takes_emails == "Newsletter" in row["tags"]

        assert customer.credit_minor ==
                 row["credit"] |> Enum.map(& &1["amount_minor"]) |> Enum.sum()

        assert Date.diff(Date.utc_today(), DateTime.to_date(customer.inserted_at)) ==
                 row["since_days"]
      end
    end
  end
end
