# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples do
  @moduledoc """
  The sample forms of the admin's form templates and field types, for the suite and for looking at them
  (`MishkaCommerce.Samples.FormsPage`). Rows are kept in memory. It is in `test/support`, so neither the CMS
  nor the package ever holds it.
  """

  use Ash.Domain, validate_config_inclusion?: false, extensions: [MishkaGervaz.Domain]

  mishka_gervaz do
    form do
      actions do
        create :create
        update :update
        read :read
      end
    end
  end

  alias MishkaCommerceWeb.FieldTypes.StructFields

  resources do
    resource MishkaCommerce.Samples.Connection
    resource MishkaCommerce.Samples.Gated
    resource MishkaCommerce.Samples.Order
    resource MishkaCommerce.Samples.Policy
    resource MishkaCommerce.Samples.Rate
    resource MishkaCommerce.Samples.Refund
    resource MishkaCommerce.Samples.Rule
  end

  @doc "What a sample rule can ask about, one of each kind."
  def conditions(_state) do
    [
      %{
        key: "total",
        label: "Order total",
        kind: :money,
        currency: "USD",
        max: 1_000_000,
        ops: [{"is at least", "at_least"}, {"is below", "below"}]
      },
      %{
        key: "weight",
        label: "Weight",
        kind: :number,
        unit: "kg",
        decimals: 2,
        max: 30,
        ops: [{"is over", "over"}]
      },
      %{
        key: "country",
        label: "Country",
        kind: :choice,
        choices: [{"Germany", "DE"}, {"France", "FR"}],
        ops: [{"is", "is"}, {"is not", "not"}]
      },
      %{key: "tag", label: "Tag", kind: :text, ops: [{"is", "is"}]},
      %{key: "first", label: "First order", kind: :none}
    ]
  end

  @doc "The options of the sample settings, as a plugin's page writes them."
  def settings(state),
    do: StructFields.options(state, :settings, struct: MishkaCommerce.Samples.Settings)
end
