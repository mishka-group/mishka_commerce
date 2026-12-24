# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Words do
  @moduledoc """
  What the shop says that no template can, since it depends on a rule: the tax beside a price, what a visitor is told of the
  stock, what a filter and an order are called. The words of a site are its own (`MishkaCmsCore.Runtime.Translations`), so a
  seller changes them on the CMS page Translations, and they are said in the language of the page.

  The words are the English ones, which are the keys: Commerce brings no other language. `ensure!/1` makes each a row of the site in
  every language it has, for a person to translate, and a word nobody translated is said in English.
  """

  require Ash.Query

  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCore.Runtime.{Translation, Translations}
  alias MishkaCommerce.{Areas, Mail}
  alias MishkaCommerce.Storefront.Pages

  @tax %{included: "Tax included", added: "Plus tax"}
  @stock %{
    in_stock: "In stock",
    few_left: "Few left",
    sold_out: "Sold out",
    pre_order: "Pre-order",
    tell_me: "Sold out"
  }
  @sorts %{
    best_match: "Best match",
    featured: "Featured",
    newest: "Newest first",
    price_up: "Lowest price first",
    price_down: "Highest price first",
    name: "By name"
  }
  @counted %{
    "%{count} things in it" => {"{$count} thing in it", "{$count} things in it"},
    "%{count} products" => {"{$count} product", "{$count} products"},
    "More than %{count} products" =>
      {"More than {$count} product", "More than {$count} products"},
    "Swipe to see %{count} photos" =>
      {"Swipe to see {$count} photo", "Swipe to see {$count} photos"}
  }
  @said [
    "Shop",
    "All products",
    "%{count} products",
    "More than %{count} products",
    "The shop is taking a break. You can look around, and buy when it is back.",
    "Refunds and returns",
    "Privacy",
    "Terms of sale",
    "Delivery",
    "Yes"
  ]

  @doc "What stands beside a price of the tax, or nil."
  @spec tax(atom() | nil) :: String.t() | nil
  def tax(kind), do: said(@tax[kind])

  @doc "What a visitor is told of the stock, from the note of `MishkaCommerce.Stock.notes/2`."
  @spec stock(atom() | nil) :: String.t() | nil
  def stock(note), do: said(@stock[note])

  @doc "What an order of a list is called."
  @spec sort(atom()) :: String.t() | nil
  def sort(sort), do: said(@sorts[sort])

  @doc "How many products a list has; `at_least?` when it counted no further."
  @spec count(non_neg_integer(), boolean()) :: String.t()
  def count(count, true),
    do: Translations.translate("More than %{count} products", count: count)

  def count(count, false), do: Translations.translate("%{count} products", count: count)

  @doc "`key` in the language of the page."
  @spec said(String.t() | nil) :: String.t() | nil
  def said(nil), do: nil
  def said(key), do: Translations.translate(key)

  @doc "Every word said from here and not in a template, for the page Translations and for its \"remove unused\"."
  @spec all() :: [String.t()]
  def all do
    [@said, Pages.first_words(), Map.values(@tax), Map.values(@stock), Map.values(@sorts)]
    |> Enum.concat()
    |> Enum.uniq()
  end

  @doc """
  Makes every word of the shop and of its emails a row of the site in each of its languages, empty until a person translates it on the page
  Translations. A row that is there stays as it is, so a second run changes nothing.

  A word that counts has its one and its many in the row of English too, which is written where it is empty: "1 product".
  """
  @spec ensure!(String.t()) :: :ok
  def ensure!(site_id) do
    said = Areas.words() ++ Mail.Words.brought(site_id)
    :ok = Translations.register(site_id, Enum.uniq(said))

    Translation
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(
      site_id == ^site_id and (language == "en" or like(language, "en-%")) and
        key in ^Map.keys(@counted) and
        (is_nil(value) or value == "")
    )
    |> Ash.read!(page: false, authorize?: false)
    |> Enum.each(&count_in_english/1)
  end

  @doc "`ensure!/1` for a site that took another language, or for every store with nil; a site that is no store is left alone."
  @spec follow(String.t() | nil) :: :ok
  def follow(nil), do: Enum.each(SiteState.get_active_sites(), &follow(&1.id))

  def follow(site_id) do
    case MishkaCommerce.public_store_profile(tenant: site_id) do
      {:ok, %{}} -> ensure!(site_id)
      _no_store -> :ok
    end
  end

  defp count_in_english(%{key: key} = row) do
    {one, many} = @counted[key]
    value = ".input {$count :number}\n.match $count\none {{#{one}}}\n* {{#{many}}}"

    row
    |> Ash.Changeset.for_update(:master_update, %{value: value}, authorize?: false)
    |> Ash.update!(authorize?: false)
  end
end
