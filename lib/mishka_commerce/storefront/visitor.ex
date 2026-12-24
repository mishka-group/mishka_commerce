# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Visitor do
  @moduledoc """
  Who looks at the shop, and how they read it: the store, the language of the page, the currency they read prices in, and
  who they are signed in as. Every read of the storefront takes one, and is made under its own policies.

      visitor = Visitor.of(site_id, "es", currency: params["currency"], actor: assigns[:current_user])

  `charged` is what the store takes, `currency` what the visitor reads (`MishkaCommerce.Store.Helpers.Rates`). A currency the
  store does not show is the store's own. A language the shop does not show is the nearest one it does, else its main one.
  `reads` are the languages whose words stand in for each other for them, in order
  (`MishkaCommerce.Store.Helpers.ShopLanguages.to_read/2`): what has no words in theirs is shown in the first it has.

  It costs two queries, for any number of prices after it, and says whether the store sells (`open?`).
  """

  use GuardedStruct

  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Helpers.{Rates, ShopLanguages}

  guardedstruct do
    field :site_id, String.t(), enforce: true
    field :language, String.t(), enforce: true
    field :main, String.t(), enforce: true, doc: "The main language of the shop."
    field :reads, list(String.t()), enforce: true, doc: "The languages they read, in order."
    field :currency, String.t(), enforce: true
    field :charged, String.t(), enforce: true
    field :rates, struct(), enforce: true
    field :open?, boolean(), default: true, doc: "Whether the store sells now."
    field :tax_in?, boolean(), default: true, doc: "Whether a price holds the tax already."
    field :actor, struct(), doc: "The person who is signed in, nil for a guest."
  end

  @doc "The visitor of a page, or nil for a site that is no store."
  @spec of(String.t(), String.t() | nil, keyword()) :: t() | nil
  def of(site_id, language, opts \\ []) do
    case MishkaCommerce.public_store_profile!(tenant: site_id, not_found_error?: false) do
      nil -> nil
      profile -> of(site_id, language, profile, opts)
    end
  end

  defp of(site_id, language, profile, opts) do
    rates = Rates.of(profile)
    [main | _others] = shown = ShopLanguages.shown(site_id)
    language = nearest(site_id, language, shown)

    struct!(__MODULE__,
      site_id: site_id,
      language: language,
      main: main,
      reads: ShopLanguages.to_read(site_id, language),
      currency: read_in(rates, opts[:currency]),
      charged: rates.base,
      rates: rates,
      open?: open?(profile),
      tax_in?: Settings.get("commerce.tax.in_prices", site_id),
      actor: opts[:actor]
    )
  end

  defp nearest(site_id, language, [main | _others] = shown) when is_binary(language) do
    site_id |> TranslationsState.chain(language) |> Enum.find(main, &(&1 in shown))
  end

  defp nearest(_site_id, _none, [main | _others]), do: main

  defp read_in(rates, asked) do
    if asked in Rates.codes(rates), do: asked, else: rates.base
  end

  @doc "Whether the store of this profile sells now."
  @spec open?(map()) :: boolean()
  def open?(%{state: state}), do: state in [:open, :setting_up]

  @doc "The currencies the visitor may read prices in, the store's own first."
  @spec currencies(t()) :: [String.t()]
  def currencies(%__MODULE__{charged: charged, rates: rates}),
    do: [charged | Rates.codes(rates)]

  @doc "The scope of a read for this visitor: their store, and who they are."
  @spec scope(t()) :: keyword()
  def scope(%__MODULE__{site_id: site_id, actor: actor}), do: [tenant: site_id, actor: actor]
end
