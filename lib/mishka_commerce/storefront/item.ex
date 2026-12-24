# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Item do
  @moduledoc """
  A product as the shop shows it, everything said and nothing left to work out: in a list, and with its `page` on the page of
  its own. `MishkaCommerce.Storefront.Items` makes it, and a block draws it.

  ## What a button of a cart is given

  `buy` is all it needs: `variant_id`, the variant it would put in, nil while the visitor has to choose one on the page of the
  product, and `way`, what a buyer can do with it: `:add`, `:pre_order` (sold ahead), `:tell_me` (ask to be told) or `:none`.
  It holds no price and no number of units, as the cart asks both again.
  """

  use GuardedStruct

  guardedstruct do
    field :id, String.t(), enforce: true
    field :name, String.t(), enforce: true
    field :tagline, String.t()
    field :href, String.t(), doc: "Nil while the store shows no page of a product."
    field :photo, map(), doc: "`%{picture:, alt:}`, or nil."

    field :look, struct(),
      doc: "`MishkaCommerce.Catalogue.Look`, what is drawn while it has no photo."

    field :price, struct(), doc: "`MishkaCommerce.Storefront.Price`."
    field :note, atom(), doc: "What `MishkaCommerce.Stock.notes/2` tells of it."
    field :stock, String.t(), doc: "The same in words."

    sub_field :buy, struct() do
      field :variant_id, String.t()
      field :way, atom(), enforce: true
    end

    sub_field :page, struct() do
      field :description, list(), default: [], doc: "Its paragraphs."
      field :photos, list(), default: [], doc: "Each as `photo`, the chosen variant's first."
      field :sku, String.t()
      field :barcode, String.t()
      field :ship_by, String.t(), doc: "When a product that is sold ahead is sent."

      sub_field :facts, list(struct()),
        structs: true,
        doc:
          "The custom fields the store put on the shop, of the product and of the chosen variant." do
        field :key, String.t(), enforce: true
        field :name, String.t(), enforce: true
        field :said, String.t(), enforce: true
        field :href, String.t(), doc: "Of a link and of a file."
      end

      sub_field :options, list(struct()), structs: true do
        field :name, String.t(), enforce: true
        field :chosen, String.t()

        sub_field :values, list(struct()), structs: true do
          field :value, String.t(), enforce: true
          field :href, String.t(), doc: "The page with this value chosen."

          field :swatch, map(),
            doc: "Its colour or the address of its picture, nil for a word alone."

          field :chosen?, boolean(), default: false
          field :gone?, boolean(), default: false, doc: "Whether none of it is left."
        end
      end

      sub_field :parts, list(struct()), structs: true do
        field :name, String.t(), enforce: true
        field :href, String.t()
        field :quantity, integer(), default: 1
      end
    end
  end

  @doc "What a buyer can do with a variant of which this is told."
  @spec way(atom()) :: :add | :pre_order | :tell_me | :none
  def way(note) when note in [:in_stock, :few_left], do: :add
  def way(note) when note in [:pre_order, :tell_me], do: note
  def way(_sold_out), do: :none
end
