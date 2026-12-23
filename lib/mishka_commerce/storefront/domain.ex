# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Domain do
  @moduledoc """
  The storefront area's part of the domain (`MishkaCommerce`): its resources and their code interface. What a visitor reads of
  the shop is in `MishkaCommerce.Storefront`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Storefront.SearchTerm do
      define :list_found_nothing, action: :found_nothing
    end

    resource MishkaCommerce.Storefront.VisitDay do
      define :count_visits, action: :seen
    end

    resource MishkaCommerce.Storefront.ShopPage
    resource MishkaCommerce.Storefront.PolicyRow
    resource MishkaCommerce.Storefront.BlockRow
    resource MishkaCommerce.Storefront.SearchRules

    resource MishkaCommerce.Storefront.ProductFeed do
      define :public_product_feed, action: :public_by_key, args: [:key]
      define :build_feed_now, action: :build_now
    end

    resource MishkaCommerce.Storefront.FeedPart do
      define :public_feed_part, action: :public_part, args: [:feed_id, :version, :place]
    end
  end
end
