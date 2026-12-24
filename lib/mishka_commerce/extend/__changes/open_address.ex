# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.OpenAddress do
  @moduledoc """
  Refuses a webhook whose address does not lead out of the server's own network (`MishkaCommerce.Extend.Sending.address/1`). The
  name is looked up once, as the save is about to begin, and never while a person still types.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Extend.Sending

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.before_transaction(changeset, fn changeset ->
      with true <- changeset.valid?,
           {:error, sentence} <-
             changeset |> Changeset.get_attribute(:secret_url) |> Sending.address() do
        Changeset.add_error(changeset, field: :secret_url, message: sentence)
      else
        _fine_or_refused_already -> changeset
      end
    end)
  end
end
