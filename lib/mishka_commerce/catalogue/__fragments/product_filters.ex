# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Fragments.ProductFilters do
  @moduledoc """
  The tabs and filters of the page Products, for both of its tables: the products and the price grid, which has a row for
  each of their variants. They have the same names and mean the same (`MishkaCommerce.Catalogue.ProductList`), so the address
  of the page keeps them when a person goes from one to the other.

  `:mark` has no control: a ready view sets it, and the page says it over the list with a button that takes it off (the
  tables name it `quiet` in their `template_options`).

  A mount on one product, `fixed_filters={%{product_id: id}}`, draws none of them.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.{Collections, ProductList}
  alias MishkaCommerce.Custom.FieldConditions
  alias MishkaCommerce.Helpers.Reader

  @every &__MODULE__.every_product?/1

  mishka_gervaz do
    table do
      filters do
        filter :state, :tabs do
          options fn ->
            [
              {dgettext("mishka_gervaz", "Live"), "live"},
              {dgettext("mishka_gervaz", "Draft"), "draft"},
              {dgettext("mishka_gervaz", "Hidden"), "hidden"},
              {dgettext("mishka_gervaz", "Low stock"), "low"},
              {dgettext("mishka_gervaz", "Sold out"), "sold_out"},
              {dgettext("mishka_gervaz", "Archived"), "archived"}
            ]
          end

          include_all dgettext_noop("mishka_gervaz", "All")
          visible @every

          counts fn _query, state ->
            if every_product?(state),
              do: Catalogue.counts(Reader.opts(state.current_user)),
              else: %{}
          end

          apply fn query, value, _state -> ProductList.narrow(query, :state, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Status") end
          end
        end

        filter :q, :text do
          visible @every
          apply fn query, value, _state -> ProductList.narrow(query, :q, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Search") end
            placeholder fn -> dgettext("mishka_gervaz", "Search a name, SKU or option…") end
          end
        end

        filter :collection, :select do
          options &Collections.choices/1
          visible @every

          apply fn query, value, %{current_user: user} ->
            ProductList.narrow(query, :collection, value, user.site_id)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Collection") end
            prompt dgettext_noop("mishka_gervaz", "Every collection")
          end
        end

        filter :type, :select do
          options fn %{current_user: user} -> Enum.map(Catalogue.types(user), &{&1, &1}) end
          visible @every
          apply fn query, value, _state -> ProductList.narrow(query, :type, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Type") end
            prompt dgettext_noop("mishka_gervaz", "Every type")
          end
        end

        filter :field, :select do
          options fn %{current_user: user} ->
            FieldConditions.picks([:product, :variant], user.site_id)
          end

          visible fn %{current_user: user} = state ->
            every_product?(state) and
              FieldConditions.picks([:product, :variant], user.site_id) != []
          end

          apply fn query, value, %{current_user: user} ->
            ProductList.narrow(query, :field, value, user.site_id)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Custom field") end
            prompt dgettext_noop("mishka_gervaz", "Every custom field")
          end
        end

        filter :order, :select do
          options fn %{current_user: user} ->
            [
              {dgettext("mishka_gervaz", "Name, A to Z"), "name"},
              {dgettext("mishka_gervaz", "Least stock first"), "stock"},
              {(user.site_id && dgettext("mishka_gervaz", "Price, low to high")) ||
                 dgettext("mishka_gervaz", "Price, low to high, by currency"), "price"}
            ]
          end

          visible @every

          apply fn query, value, %{current_user: user} ->
            ProductList.narrow(query, :order, value, user.site_id)
          end

          ui do
            label fn -> dgettext("mishka_gervaz", "Order") end
            prompt dgettext_noop("mishka_gervaz", "Newest first")
          end
        end

        filter :mark, :select do
          options fn ->
            [
              {dgettext("mishka_gervaz", "Buyers wait for it"), "waiting"},
              {dgettext("mishka_gervaz", "Sets"), "sets"}
            ]
          end

          visible @every
          apply fn query, value, _state -> ProductList.narrow(query, :mark, value) end

          ui do
            label fn -> dgettext("mishka_gervaz", "Asked for") end
            prompt dgettext_noop("mishka_gervaz", "Asked for or not")
          end
        end
      end

      hooks do
        on_load fn query, %{filter_values: values, current_user: user} ->
          shown = query |> ProductList.shown(values) |> Reader.over(user.site_id)
          {:cont, shown}
        end
      end
    end
  end

  @doc "Whether the table is of every product, and not of the variants of one."
  @spec every_product?(map()) :: boolean()
  def every_product?(%{filter_values: values}), do: not is_map_key(values, :product_id)
end
