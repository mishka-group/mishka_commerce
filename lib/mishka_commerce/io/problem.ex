# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Problem do
  @moduledoc """
  A row of a file that could not be brought in: its line, the column when it is one, and what is wrong in a sentence a person can
  act on. A run keeps the first thousand and counts the rest (`MishkaCommerce.Io.Run`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    extensions: [MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Io.Fragments.Kept, MishkaCommerce.Io.Fragments.ProblemTable]

  postgres do
    table "mishka_commerce_io_problems"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :run, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end

    custom_indexes do
      index [:run_id, :line]
    end
  end

  actions do
    create :system_write do
      description "Notes what is wrong with a row."
      primary? true
      accept [:run_id, :line, :column, :words]
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :line, :integer, allow_nil?: false, public?: true
    attribute :column, :string, public?: true, constraints: [max_length: 200]

    attribute :words, :string do
      allow_nil? false
      public? true
      sensitive? true
      constraints max_length: 1_000
    end
  end

  identities do
    identity :one_per_store, [:id]
  end
end
