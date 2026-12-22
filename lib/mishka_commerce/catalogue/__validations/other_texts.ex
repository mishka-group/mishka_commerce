# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Validations.OtherTexts do
  @moduledoc """
  The words of a collection in the other languages: each language is one of the site's, is not the main one, whose words are the
  collection's own `name` and `note`, and is there once.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.Helpers.CollectionWords

  @impl true
  def validate(%{data: data} = changeset, _opts, _context) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)
    [_main | others] = Languages.site(site_id)
    held = Enum.map(Map.get(data, :texts) || [], &CollectionWords.language/1)

    given =
      changeset
      |> Changeset.get_attribute(:texts)
      |> List.wrap()
      |> Enum.map(&CollectionWords.language/1)

    cond do
      Enum.any?(given, &(&1 not in others and &1 not in held)) ->
        {:error,
         field: :texts,
         message: dgettext_noop("errors", "has a language that is not another one of this site")}

      Enum.uniq(given) != given ->
        {:error, field: :texts, message: dgettext_noop("errors", "has a language twice")}

      true ->
        :ok
    end
  end
end
