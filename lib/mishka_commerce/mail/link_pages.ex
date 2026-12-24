# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.LinkPages do
  @moduledoc """
  The pages of the site the links of an email open. Each is a page of the CMS as any other of the shop
  (`MishkaCommerce.Storefront.Pages`), found by the `record` in its `extra`, with a key in its address that nobody can guess.

  | Kind | Shows |
  |---|---|
  | `:order` | an order as it stands |
  | `:pay` | what is owed of it, and the ways to pay it |
  | `:stop` | whether the emails stop |
  | `:confirm` | whether an address wants to be told that a product is back |

  What such a page shows is `MishkaCommerce.Mail.LinkSource`, and what keeps its address private is in `mail/hooks/page/`.
  """

  alias MishkaCmsCore.Runtime.States.WebRunTimeMetaDataState
  alias MishkaCommerce.Store.Helpers.ShopLanguages
  alias MishkaCommerce.Storefront.Address

  @typedoc "What a page behind a link is for."
  @type kind :: :order | :pay | :stop | :confirm

  @records %{
    "commerce:order_link" => :order,
    "commerce:pay_link" => :pay,
    "commerce:stop_link" => :stop,
    "commerce:back_in_stock_link" => :confirm
  }

  @doc "Which of the pages shows `record`, nil for any other page."
  @spec kind(term()) :: kind() | nil
  def kind(record), do: @records[record]

  @doc "The records the pages show."
  @spec records() :: [String.t()]
  def records, do: Map.keys(@records)

  @doc "The address of the page of `kind` for a key, in `language` or in the main one of the shop; nil when the site does not show it."
  @spec address(kind(), String.t(), String.t() | nil, String.t()) :: String.t() | nil
  def address(kind, key, language, site_id) do
    [main | _others] = shown = ShopLanguages.shown(site_id)
    language = if language in shown, do: language, else: main
    {record, ^kind} = Enum.find(@records, &(elem(&1, 1) == kind))
    Address.plain(site_id, record, language, %{"token" => key})
  end

  @doc "Whether the site shows the page that stops the emails: without it no email goes out that a buyer must be able to stop."
  @spec stoppable?(String.t()) :: boolean()
  def stoppable?(site_id), do: address(:stop, "key", nil, site_id) != nil

  @doc "The kind and the key of the page that answers `path` on the site called `site`, nil when it is another one. Read from memory."
  @spec at(String.t(), String.t()) :: {kind(), String.t()} | nil
  def at(path, site) do
    with {:ok, %{record: record}, %{"token" => key}} <-
           WebRunTimeMetaDataState.resolve(path, site),
         kind when kind != nil <- kind(record) do
      {kind, key}
    else
      _another_page -> nil
    end
  end
end
