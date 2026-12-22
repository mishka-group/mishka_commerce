# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.SetLanguage do
  @moduledoc """
  Shows a language of a product or takes it back to a draft, by the action's `language` and `state`. A
  language goes live with a name alone. The main one goes with the product and is refused here.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Product, ProductText}

  @impl true
  def change(changeset, _opts, context) do
    Changeset.after_action(changeset, fn changeset, product ->
      language = Changeset.get_argument(changeset, :language)
      state = Changeset.get_argument(changeset, :state)

      with {:ok, text} <- text(product, language),
           {:ok, _text} <- set(text, state, context),
           do: {:ok, product}
    end)
  end

  defp text(%{id: id, site_id: site_id}, language) do
    query = Ash.Query.filter(ProductText, product_id == ^id and language == ^language)

    case {hd(Languages.site(site_id)), Ash.read_one!(query, tenant: site_id, authorize?: false)} do
      {^language, _text} ->
        refuse(dgettext_noop("errors", "is the main one: it is live when the product is"))

      {_main, nil} ->
        refuse(dgettext_noop("errors", "is not translated yet"))

      {_main, text} ->
        {:ok, text}
    end
  end

  defp refuse(message), do: {:error, field: :language, message: message}

  defp set(text, state, context) do
    Ash.update(text, %{state: state},
      tenant: text.site_id,
      actor: context.actor,
      authorize?: context.authorize?,
      context: %{accessing_from: %{source: Product, name: :texts}}
    )
  end
end
