# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.ReturnLine do
  @moduledoc """
  How many pieces of one line of an order come back, with what the page needs to show them and what they cost the buyer, tax with it.

  All the returns of a line together are never more than the pieces the buyer got, and never worth more than the line cost
  (`MishkaCommerce.Returns.Delivered`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Resources.Fragments.ReturnPolicies]

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Returns.Return

  @kept [:product_id, :variant_id, :name, :variant_name, :sku, :look, :image]

  postgres do
    table "mishka_commerce_return_lines"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :return, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end

    custom_indexes do
      index [:return_id, :position]
      index [:order_line_id]
    end

    check_constraints do
      check_constraint :quantity, "return_line_above_zero",
        check: "quantity > 0",
        message: "is more than nothing"
    end
  end

  actions do
    read :read do
      primary? true
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_write do
      primary? true
      accept [:return_id, :order_line_id, :position, :quantity, :bought, :amount | @kept]
    end
  end

  policies do
    policy action(:system_write) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :order_line_id, :uuid, allow_nil?: false, public?: true
    attribute :position, :integer, allow_nil?: false, public?: true
    attribute :product_id, :uuid, public?: true
    attribute :variant_id, :uuid, public?: true
    attribute :name, :string, allow_nil?: false, public?: true
    attribute :variant_name, :string, public?: true
    attribute :sku, :string, public?: true, constraints: [max_length: 120]
    attribute :image, :string, public?: true, constraints: [max_length: 2000]

    attribute :look, :map do
      public? true
      filterable? false
      sortable? false
      description "A copy of the look of the line of the order (`MishkaCommerce.Catalogue.Look`)."
    end

    attribute :quantity, :integer, allow_nil?: false, public?: true
    attribute :bought, :integer, allow_nil?: false, public?: true
    attribute :amount, Amount, allow_nil?: false, public?: true, constraints: [min: 0]
  end

  relationships do
    belongs_to :return, Return, allow_nil?: false, attribute_public?: true
  end

  identities do
    identity :a_line_once, [:return_id, :order_line_id]
  end

  @doc "What is copied from the line of the order."
  @spec kept() :: [atom()]
  def kept, do: @kept
end
