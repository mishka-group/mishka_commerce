# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Events do
  @moduledoc """
  Every `commerce:*` name, once. A name is read through its own function, so a typing mistake does
  not compile: `order_before_place/0` is `"commerce:order:before_place"`, the name without its
  `commerce:` and with `_` for `:`.

  There are four sorts (ADR 0001):

    * a **place** on a page (`places/0`): `place/1` says which page, slot and area of
      `MishkaCmsCoreWeb.Live.Admin.PageParts` it is. A plugin fills it with `MishkaCommerce.Slot`;
    * a **list** a plugin adds to (`lists/0`): one plugin kind each, read with
      `MishkaCommerce.Plugins.all/2`;
    * a **question** (`questions/0`): asked with `MishkaCommerce.PluginRun.ask/4` before Commerce
      does something, and its answer is read;
    * a **notice** (`notices/0`): told with `MishkaCommerce.PluginRun.tell/3` after it happened.

  `MishkaCommerce.Hooks.Notices` gives the notices to the installer's list of events, which Mishka
  Automation offers as what a workflow starts on, so a new one needs nothing more.

  A new name is one line in the block of its own area below.
  """

  # {name, page, kind of page part, area of the page}
  @places [
    # Overview
    {"commerce:overview:cards", "commerce.overview", :panel, "cards"},
    {"commerce:overview:needs", "commerce.overview", :fact, "needs"},
    # Orders
    {"commerce:orders:filters", "commerce.orders", :filter, nil},
    {"commerce:orders:bulk_actions", "commerce.orders", :bulk_action, nil},
    {"commerce:orders:columns", "commerce.orders", :column, nil},
    {"commerce:order:actions", "commerce.order", :header_action, nil},
    {"commerce:order:main", "commerce.order", :panel, "main"},
    {"commerce:order:timeline", "commerce.order", :panel, "timeline"},
    {"commerce:order:side", "commerce.order", :panel, "side"},
    {"commerce:order:risk", "commerce.order", :panel, "risk"},
    # Catalogue
    {"commerce:products:filters", "commerce.products", :filter, nil},
    {"commerce:products:grid_columns", "commerce.products", :column, "grid"},
    {"commerce:products:columns", "commerce.products", :column, "list"},
    {"commerce:product:actions", "commerce.product", :header_action, nil},
    {"commerce:product:main", "commerce.product", :panel, "main"},
    {"commerce:product:timeline", "commerce.product", :panel, "timeline"},
    {"commerce:product:side", "commerce.product", :panel, "side"},
    {"commerce:product_edit:set", "commerce.product_edit", :section, "set"},
    {"commerce:product_edit:sections", "commerce.product_edit", :section, "sections"},
    {"commerce:product_edit:related", "commerce.product_edit", :section, "related"},
    {"commerce:product_edit:sold_out", "commerce.product_edit", :section, "sold_out"},
    {"commerce:collection:side", "commerce.collection", :panel, "side"},
    # Stock
    {"commerce:stock:filters", "commerce.stock", :filter, nil},
    {"commerce:stock:locations", "commerce.stock", :panel, "locations"},
    # Delivery
    {"commerce:shipment:actions", "commerce.shipment", :header_action, nil},
    {"commerce:shipment:side", "commerce.shipment", :panel, "side"},
    {"commerce:shipping:pickup", "commerce.shipping", :section, "pickup"},
    {"commerce:shipping:local", "commerce.shipping", :section, "local"},
    {"commerce:zone:side", "commerce.zone", :panel, "side"},
    # Returns
    {"commerce:returns:filters", "commerce.returns", :filter, nil},
    {"commerce:return:actions", "commerce.return", :header_action, nil},
    {"commerce:return:money", "commerce.return", :panel, "money"},
    {"commerce:return:side", "commerce.return", :panel, "side"},
    # Carts
    {"commerce:carts:recovery", "commerce.carts", :section, "recovery"},
    {"commerce:cart:actions", "commerce.cart", :header_action, nil},
    {"commerce:cart:side", "commerce.cart", :panel, "side"},
    # Buyers
    {"commerce:customers:tiles", "commerce.customers", :panel, "tiles"},
    {"commerce:customers:groups", "commerce.customers", :tab, "groups"},
    {"commerce:customer:actions", "commerce.customer", :header_action, nil},
    {"commerce:customer:tiles", "commerce.customer", :panel, "tiles"},
    {"commerce:customer:main", "commerce.customer", :panel, "main"},
    {"commerce:customer:credit", "commerce.customer", :panel, "credit"},
    {"commerce:customer:timeline", "commerce.customer", :panel, "timeline"},
    {"commerce:customer:side", "commerce.customer", :panel, "side"},
    # Offers
    {"commerce:discount:actions", "commerce.discount", :header_action, nil},
    {"commerce:discount:side", "commerce.discount", :panel, "side"},
    # Pay
    {"commerce:provider:side", "commerce.provider", :panel, "side"},
    {"commerce:tax:buyers", "commerce.tax", :section, "buyers"},
    # Storefront
    {"commerce:storefront:blocks", "commerce.storefront", :section, "blocks"},
    # Mail
    {"commerce:emails:campaigns", "commerce.emails", :section, "campaigns"},
    # Store
    {"commerce:settings:sections", "commerce.settings", :section, nil},
    {"commerce:stores:columns", "commerce.stores", :column, nil},
    {"commerce:store:cards", "commerce.store", :panel, "cards"},
    # Extend
    {"commerce:extend:cards", "commerce.extend", :panel, "cards"},
    {"commerce:module:side", "commerce.module", :panel, "side"},
    {"commerce:developers:tools", "commerce.developers", :section, "tools"},
    # On a phone: the same pages, in their own area
    {"commerce:mobile:tabs", "commerce.overview", :tab, "mobile"},
    {"commerce:mobile:return", "commerce.return", :panel, "mobile"},
    {"commerce:mobile:cart", "commerce.cart", :panel, "mobile"},
    {"commerce:mobile:product", "commerce.product", :panel, "mobile"},
    {"commerce:mobile:customer", "commerce.customer", :panel, "mobile"},
    {"commerce:mobile:discount", "commerce.discount", :panel, "mobile"},
    {"commerce:mobile:couriers", "commerce.shipping", :section, "mobile"},
    {"commerce:mobile:providers", "commerce.payments", :section, "mobile"},
    {"commerce:mobile:plugin", "commerce.module", :panel, "mobile"}
  ]

  @lists [
    # Orders
    "commerce:order:steps",
    "commerce:order:documents",
    # Catalogue
    "commerce:product_edit:kinds",
    "commerce:collections:rules",
    # Delivery
    "commerce:shipping:rates",
    "commerce:shipping:carriers",
    # Returns
    "commerce:returns:reasons",
    "commerce:returns:ways",
    # Buyers
    "commerce:segments:fields",
    # Offers
    "commerce:discount:kinds",
    # Pay
    "commerce:payments:providers",
    "commerce:provider:methods",
    "commerce:tax:services",
    "commerce:payouts:exports",
    # Storefront
    "commerce:storefront:policies",
    "commerce:storefront:search",
    "commerce:storefront:feeds",
    "commerce:storefront:tags",
    "commerce:languages:markets",
    "commerce:languages:texts",
    # Numbers
    "commerce:reports:kinds",
    "commerce:reports:splits",
    "commerce:live:events",
    "commerce:live:boxes",
    # Mail
    "commerce:emails:channels",
    # Custom
    "commerce:fields:kinds",
    "commerce:fields:records",
    "commerce:rules:parts",
    # Io
    "commerce:io:formats",
    "commerce:io:sources",
    # Store
    "commerce:plan:meters"
  ]

  # The name two pages give one list, and the list it is.
  @same_list %{
    "commerce:discounts:kinds" => "commerce:discount:kinds",
    "commerce:fulfilment:carriers" => "commerce:shipping:carriers"
  }

  # {name, the keys of the payload a plugin may change}. With none it lets the thing go on or refuses.
  @changes [
    # Catalogue
    {"commerce:product:before_publish", []},
    {"commerce:product:before_delete", []},
    {"commerce:product:before_show", []},
    # Stock
    {"commerce:stock:before_move", []},
    # Carts and checkout
    {"commerce:cart:before_add", [:unit_price_minor]},
    {"commerce:checkout:before_start", []},
    # Orders
    {"commerce:order:before_place", []},
    {"commerce:order:before_step", []},
    {"commerce:order:before_change", []},
    {"commerce:order:before_refund", []},
    # Pay
    {"commerce:refund:before_send", []},
    {"commerce:tax:before_calculate", [:lines]},
    # Returns
    {"commerce:return:before_accept", []},
    # Delivery
    {"commerce:shipment:before_label", []},
    # Offers
    {"commerce:discount:before_apply", [:amount_minor]},
    # Buyers
    {"commerce:customer:before_merge", []},
    # Storefront
    {"commerce:search:before_query", [:query]},
    # Mail
    {"commerce:email:before_send", [:subject, :body]},
    # Custom
    {"commerce:fields:before_save", []},
    # Io
    {"commerce:io:before_import", [:rows]},
    {"commerce:io:before_export", [:rows]},
    # Extend
    {"commerce:extend:before_switch_off", []},
    # Store
    {"commerce:store:before_create", []},
    {"commerce:store:before_pause", []},
    {"commerce:store:before_close", []},
    {"commerce:plan:before_change", []}
  ]

  @questions Enum.map(@changes, &elem(&1, 0))

  @notices [
    # Catalogue
    "commerce:product:created",
    "commerce:product:updated",
    "commerce:product:published",
    "commerce:product:deleted",
    "commerce:collection:created",
    "commerce:collection:updated",
    "commerce:collection:deleted",
    # Stock
    "commerce:stock:moved",
    "commerce:stock:ran_low",
    "commerce:stock:came_back",
    "commerce:stock:back_for_buyer",
    "commerce:stock:confirm_buyer",
    # Carts and checkout
    "commerce:cart:left",
    "commerce:checkout:paid",
    "commerce:payment:accepted",
    # Orders
    "commerce:order:placed",
    "commerce:order:paid",
    "commerce:order:changed",
    "commerce:order:step_done",
    "commerce:order:refunded",
    # Pay
    "commerce:refund:sent",
    "commerce:payout:paid",
    "commerce:payout:failed",
    # Returns
    "commerce:return:asked",
    "commerce:return:received",
    # Delivery
    "commerce:shipment:moved",
    # Buyers
    "commerce:customer:erased",
    "commerce:segment:joined",
    "commerce:segment:left",
    # Store
    "commerce:store:created",
    "commerce:store:opened",
    "commerce:store:paused",
    "commerce:store:closed",
    "commerce:plan:changed"
  ]

  @place_names Enum.map(@places, &elem(&1, 0))
  @names @place_names ++ @lists ++ Map.keys(@same_list) ++ @questions ++ @notices

  @typedoc "Where a place is drawn: the page's key, the slot and, for a slot with columns, its area."
  @type place :: %{page: String.t(), kind: atom(), area: String.t() | nil}

  for "commerce:" <> rest = name <- @names do
    function = rest |> String.replace(":", "_") |> String.to_atom()

    @doc "`#{inspect(name)}`"
    @spec unquote(function)() :: String.t()
    def unquote(function)(), do: unquote(name)
  end

  @doc "Every name."
  @spec all() :: [String.t()]
  def all, do: @names

  @doc "The places of the pages."
  @spec places() :: [String.t()]
  def places, do: @place_names

  @doc "The lists a plugin adds to, a list two pages name counted once."
  @spec lists() :: [String.t()]
  def lists, do: @lists

  @doc "The questions asked before Commerce does something."
  @spec questions() :: [String.t()]
  def questions, do: @questions

  @doc """
  The keys of a question's payload a plugin may change. `MishkaCommerce.PluginRun.ask/4` leaves the rest
  as the caller gave them.

      MishkaCommerce.Events.changes("commerce:cart:before_add")
      #=> [:unit_price_minor]
  """
  @spec changes(String.t()) :: [atom()]
  for {name, keys} <- @changes do
    def changes(unquote(name)), do: unquote(keys)
  end

  @doc "The notices told after something happened."
  @spec notices() :: [String.t()]
  def notices, do: @notices

  @doc """
  Where the place `name` is drawn, or `:error` for a name that is not a place.

      MishkaCommerce.Events.place("commerce:order:side")
      #=> {:ok, %{page: "commerce.order", kind: :panel, area: "side"}}
  """
  @spec place(String.t()) :: {:ok, place()} | :error
  for {name, page, kind, area} <- @places do
    def place(unquote(name)),
      do: {:ok, %{page: unquote(page), kind: unquote(kind), area: unquote(area)}}
  end

  def place(_name), do: :error

  @doc """
  The one name of a list, whichever page's name for it is given:

      MishkaCommerce.Events.list("commerce:discounts:kinds")
      #=> "commerce:discount:kinds"
  """
  @spec list(String.t()) :: String.t()
  def list(name), do: Map.get(@same_list, name, name)

  @doc "A guarded_struct validator: the field names a place."
  @spec place_field(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def place_field(field, name), do: one_of(field, name, @place_names, "a place")

  @doc "A guarded_struct validator: the field names a question."
  @spec question_field(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def question_field(field, name), do: one_of(field, name, @questions, "a question")

  @doc "A guarded_struct validator: the field names a notice."
  @spec notice_field(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def notice_field(field, name), do: one_of(field, name, @notices, "a notice")

  defp one_of(field, name, names, what) do
    case name in names do
      true -> {:ok, field, name}
      false -> {:error, field, "#{inspect(name)} is not #{what} of MishkaCommerce.Events"}
    end
  end
end
