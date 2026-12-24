# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.FilePart do
  @moduledoc """
  A piece of the file of a run (`MishkaCommerce.Io.Run`), packed: of the file a person brought (`:in`) or of the one that is made for
  them (`:out`). A file is its parts in their order, so one of any size is written, read and sent without being held whole, and a run
  that was stopped finds what is there already.

  Only the system reads and writes a part: a person gets the file through its run (`MishkaCommerce.Io.Files`).
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    fragments: [MishkaCommerce.Io.Fragments.Kept]

  postgres do
    table "mishka_commerce_io_parts"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :run, on_delete: :delete, match_with: [site_id: :site_id], match_type: :full
    end
  end

  actions do
    create :system_write do
      description "Writes a part of a file."
      primary? true
      accept [:run_id, :of, :place, :body]
    end
  end

  policies do
    policy action_type(:read) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id
    attribute :of, :atom, allow_nil?: false, constraints: [one_of: [:in, :out]]
    attribute :place, :integer, allow_nil?: false
    attribute :body, :binary, allow_nil?: false, sensitive?: true
  end

  identities do
    identity :one_per_store, [:id]
    identity :one_a_place, [:run_id, :of, :place]
  end
end
