# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.ShopLanguages do
  @moduledoc """
  The languages a shop is in: those of the site (`MishkaCmsCore.Runtime.Languages`), its main one first, without
  the ones the store does not show yet.

      ShopLanguages.shown(site_id)
      #=> ["en", "es"]

  A language is added in the CMS, and the store shows it at once. One that is not translated yet is taken out of
  the shop on the page Languages and currencies, and stays in the rest of the site
  (`commerce.languages.hidden`). The main language is always shown, since a text that is missing is read in it.
  """

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Settings

  @hidden "commerce.languages.hidden"

  @doc "The languages the shop shows, the main one first."
  @spec shown(String.t()) :: [String.t()]
  def shown(site_id) do
    [main | others] = Languages.site(site_id)
    [main | others -- Settings.get(@hidden, site_id)]
  end

  @doc "Shows the shop in `language`, or no longer does, as `actor`. The main one stays."
  @spec show(map(), String.t(), boolean(), String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def show(actor, language, show?, site_id) do
    [_main | others] = Languages.site(site_id)
    hidden = Settings.get(@hidden, site_id)

    case {language in others, show?} do
      {false, _show?} -> {:error, :not_a_choice}
      {true, true} -> Settings.put(actor, @hidden, hidden -- [language], site_id)
      {true, false} -> Settings.put(actor, @hidden, Enum.uniq([language | hidden]), site_id)
    end
  end
end
