# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Preparations.InCollection do
  @moduledoc """
  Keeps a visitor's read of `MishkaCommerce.Catalogue.Product` to the collection at the address `slug`, in its order. The
  address of none, of a hidden one, of a deleted one and of another store's keep nothing.

  With a `language` other than the main one of the site, a product is there once its words in it are live, as a page in that
  language could not name it otherwise, and an order by name is by the name in it.

  The collection is found with `:public_by_slug`, the read of a visitor. Its rules are then read as the system: they are
  closed to the visitor, and what they come to is not. An order the visitor asks for goes before the collection's own.
  """

  use Ash.Resource.Preparation

  import Ash.Expr, only: [expr: 1]
  require Ash.Query

  alias Ash.Query
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Collection, Collections}

  @impl true
  def prepare(%{tenant: site_id} = query, _opts, _context) do
    language = Query.get_argument(query, :language)

    case at(Query.get_argument(query, :slug), site_id) do
      nil -> Query.filter(query, false)
      collection -> of(query, collection, language || main(site_id))
    end
  end

  defp at(slug, site_id) when is_binary(slug) and is_binary(site_id) do
    Collection
    |> Query.for_read(:public_by_slug, %{slug: slug}, tenant: site_id, authorize?: false)
    |> Query.ensure_selected([:rules, :match])
    |> Ash.read_one!()
  end

  defp at(_slug, _site_id), do: nil

  defp of(query, %{site_id: site_id} = collection, language) do
    query
    |> Query.filter(^Collections.holding(collection))
    |> said_in(language, main(site_id))
    |> Collections.in_order(collection, language)
  end

  defp said_in(query, main, main), do: query

  defp said_in(query, language, _main),
    do: Query.filter(query, ^expr(exists(texts, language == ^language and state == :live)))

  defp main(site_id), do: hd(Languages.site(site_id))
end
