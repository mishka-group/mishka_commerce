# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.SaveText do
  @moduledoc "Saves `MishkaCommerce.Mail.EmailText` for the store of the person who presses Save, in a language the store has."

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Mail.Templates
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @impl true
  def create(changeset, _opts, %{actor: actor}) when is_map(actor) do
    {:ok, asked} = Ash.Changeset.apply_attributes(changeset)

    with {:ok, site_id} when is_binary(site_id) <- FormStore.of(changeset.tenant, actor),
         :ok <- shown(asked.language, site_id),
         before = Templates.of(asked.email, site_id),
         {:ok, _template} <-
           Templates.write(asked.email, words(asked), tenant: site_id, actor: actor) do
      {:ok, %{asked | before: Templates.kept(before)}}
    else
      {:error, error} -> {:error, error}
      _no_store_of_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  def create(_changeset, _opts, _context), do: {:error, Ash.Error.Forbidden.exception([])}

  defp words(asked), do: Map.take(asked, [:language, :heading, :text, :code])

  defp shown(language, site_id) do
    if language in ShopLanguages.shown(site_id),
      do: :ok,
      else:
        {:error,
         InvalidAttribute.exception(
           field: :language,
           message: dgettext_noop("errors", "The shop is not in this language.")
         )}
  end
end
