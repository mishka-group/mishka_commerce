# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Repo do
  @moduledoc """
  The repo this extension's suite runs against on its own. Inside the CMS the resources write
  through the CMS's own repo instead: `config :mishka_cms_core, repo: ...` names it, and every
  `postgres do repo ... end` here reads that setting.
  """

  use AshPostgres.Repo, otp_app: :mishka_commerce

  # The CMS, its CI and its extensions run on PostgreSQL 18 (`mishka_cms`).
  def min_pg_version, do: %Version{major: 18, minor: 0, patch: 0}

  # Don't open unnecessary transactions; `false` is the default from 4.0 on.
  def prefer_transaction?, do: false

  # Must match the CMS's `MishkaCms.Repo`: a user's `email` is a `citext` column.
  def installed_extensions do
    [
      "ash-functions",
      "citext",
      AshMoney.AshPostgresExtension,
      MishkaCommerce.Storefront.SearchFunctions
    ]
  end
end
