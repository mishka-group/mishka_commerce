# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.MakeSecret do
  @moduledoc """
  Makes the signing secret of a `MishkaCommerce.Extend.Webhook`: `whsec_` and 32 random bytes. The row keeps it sealed, and the
  answer has it once, in the metadata `:plaintext_secret`. The one it takes the place of is kept for a day.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Helpers.Secret

  @day 86_400

  @impl true
  def change(changeset, _opts, _context) do
    secret = "whsec_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

    changeset
    |> Changeset.force_change_attributes(before(changeset))
    |> Changeset.before_action(fn changeset ->
      at = {changeset.resource, changeset.tenant || Changeset.get_attribute(changeset, :site_id)}
      sealed = Secret.seal(secret, Secret.place(at, :secret))
      Changeset.force_change_attribute(changeset, :secret, sealed)
    end)
    |> Changeset.after_action(fn _changeset, made ->
      {:ok, Ash.Resource.put_metadata(made, :plaintext_secret, secret)}
    end)
  end

  defp before(%{action_type: :update, data: %{secret: sealed} = webhook}) do
    case Secret.open(sealed, Secret.place(webhook, :secret)) do
      {:ok, text} ->
        %{
          old_secret: Secret.seal(text, Secret.place(webhook, :old_secret)),
          old_secret_until: DateTime.add(DateTime.utc_now(), @day, :second)
        }

      _cannot_be_read ->
        %{old_secret: nil, old_secret_until: nil}
    end
  end

  defp before(_new), do: %{}
end
