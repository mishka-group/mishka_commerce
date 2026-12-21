# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce do
  @moduledoc """
  Mishka Commerce's Ash domain: a shop inside Mishka CMS, one install with many stores, each with
  its own payments. A store is a site of the CMS.

  Each area keeps its resources, its code interface and its JSON:API routes in a fragment of its own,
  `MishkaCommerce.<Area>.Domain`. What crosses the areas lives here: the event log.
  """

  use Ash.Domain,
    otp_app: :mishka_commerce,
    validate_config_inclusion?: false,
    extensions: [AshJsonApi.Domain, MishkaGervaz.Domain],
    fragments: [
      MishkaCommerce.Store.Domain,
      MishkaCommerce.Catalogue.Domain,
      MishkaCommerce.Stock.Domain,
      MishkaCommerce.Pay.Domain,
      MishkaCommerce.Storefront.Domain,
      MishkaCommerce.Carts.Domain,
      MishkaCommerce.Orders.Domain,
      MishkaCommerce.Delivery.Domain,
      MishkaCommerce.Returns.Domain,
      MishkaCommerce.Buyers.Domain,
      MishkaCommerce.Offers.Domain,
      MishkaCommerce.Numbers.Domain,
      MishkaCommerce.Mail.Domain,
      MishkaCommerce.Custom.Domain,
      MishkaCommerce.Extend.Domain,
      MishkaCommerce.Io.Domain
    ]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  json_api do
    error_handler {MishkaCmsCore.JsonApiErrors, :plain, []}

    open_api do
      tag "MishkaCommerce"
      group_by :domain
    end
  end

  resources do
    resource MishkaCommerce.EventLog
  end
end
