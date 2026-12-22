# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Fragments.AtPlace do
  @moduledoc """
  What a row about one variant at one place has: both, of the row's own store. It goes with its variant, and a place
  with rows is never deleted. `shelf` is the variant again, as whoever keeps the stock may read it.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, data_layer: AshPostgres.DataLayer

  postgres do
    references do
      reference :variant, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
      reference :location, on_delete: :nothing, match_with: [site_id: :site_id], match_type: :full
      reference :shelf, ignore?: true
    end
  end

  relationships do
    belongs_to :shelf, MishkaCommerce.Stock.Shelf do
      source_attribute :variant_id
      define_attribute? false
    end

    belongs_to :variant, MishkaCommerce.Catalogue.Variant do
      allow_nil? false
      attribute_public? true
    end

    belongs_to :location, MishkaCommerce.Stock.Location do
      allow_nil? false
      attribute_public? true
    end
  end
end
