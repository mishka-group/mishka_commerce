# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.MakeSecret do
  @moduledoc """
  Makes the signing secret of a `MishkaCommerce.Extend.Webhook`: `whsec_` and 32 random bytes. The row keeps it sealed, and the
  answer has it once, in the metadata `:plaintext_secret`.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Helpers.Secret

  @impl true
  def change(changeset, _opts, _context) do
    secret = "whsec_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

    changeset
    |> Changeset.force_change_attribute(:secret, Secret.seal(secret))
    |> Changeset.after_action(fn _changeset, made ->
      {:ok, Ash.Resource.put_metadata(made, :plaintext_secret, secret)}
    end)
  end
end
