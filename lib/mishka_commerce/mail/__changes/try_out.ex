# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.TryOut do
  @moduledoc """
  A letter a person of the store sends to themself, to see how an email looks. It goes to the address of their own account and nowhere
  else, says that it is a test, and has a sample in it and nothing of a buyer.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Mail.Kind
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @impl true
  def change(changeset, _opts, %{actor: actor}),
    do: Changeset.before_action(changeset, &filled(&1, actor))

  defp filled(%{tenant: site_id} = changeset, %{email: address}) do
    email = Changeset.get_attribute(changeset, :email)
    language = to_string(Changeset.get_attribute(changeset, :language))

    cond do
      Kind.fetch(email, site_id) == :error ->
        refused(changeset, :email, dgettext_noop("errors", "The store has no such email."))

      language not in ShopLanguages.shown(site_id) ->
        refused(
          changeset,
          :language,
          dgettext_noop("errors", "The shop is not in this language.")
        )

      true ->
        Changeset.force_change_attributes(changeset, %{
          to: address,
          trial: true,
          once: "trial:" <> Ash.UUIDv7.generate()
        })
    end
  end

  defp filled(changeset, _nobody),
    do: refused(changeset, :email, dgettext_noop("errors", "Sign in to send yourself a test."))

  defp refused(changeset, field, message),
    do: Changeset.add_error(changeset, field: field, message: message)
end
