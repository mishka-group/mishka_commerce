# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Points do
  @moduledoc """
  Where a plugin joins Commerce, in plain words: each name of `MishkaCommerce.Events` with what it is for, and whether Commerce
  asks, tells or draws it already (`now?/1`). The pages Extend, One plugin and Developers read it, and `docs/plugins/events.md`
  is held against it by a test.

      Points.words("commerce:order:before_place")
      #=> "Before an order is placed"
      Points.sort("commerce:order:before_place")
      #=> :question
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Events
  alias MishkaCommerceWeb.SidebarMenu

  @typedoc "What a name is: a place on a page, a list a plugin adds to, a question or a notice."
  @type sort :: :place | :list | :question | :notice

  @lists %{
    "commerce:order:steps" => gettext_noop("A step of the order flow"),
    "commerce:order:documents" => gettext_noop("A paper of an order"),
    "commerce:product_edit:kinds" => gettext_noop("A kind of product"),
    "commerce:product_edit:palettes" => gettext_noop("Colours for a product without a photo"),
    "commerce:collections:rules" => gettext_noop("A rule for a collection"),
    "commerce:shipping:rates" => gettext_noop("A kind of delivery rate"),
    "commerce:shipping:carriers" => gettext_noop("A courier"),
    "commerce:shipping:distances" => gettext_noop("A way to measure a distance"),
    "commerce:returns:reasons" => gettext_noop("A reason for a return"),
    "commerce:returns:ways" => gettext_noop("A way to settle a return"),
    "commerce:segments:fields" => gettext_noop("A field for a segment of buyers"),
    "commerce:discount:kinds" => gettext_noop("A kind of discount"),
    "commerce:payments:providers" => gettext_noop("A payment provider"),
    "commerce:provider:methods" => gettext_noop("A way to pay"),
    "commerce:tax:services" => gettext_noop("A tax service"),
    "commerce:payouts:exports" => gettext_noop("A file of the payouts"),
    "commerce:storefront:policies" => gettext_noop("A policy page of the shop"),
    "commerce:storefront:search" => gettext_noop("A search for the shop"),
    "commerce:storefront:blocks" => gettext_noop("A block for the pages of the shop"),
    "commerce:storefront:feeds" => gettext_noop("A product feed"),
    "commerce:storefront:tags" => gettext_noop("A script on the pages of the shop"),
    "commerce:languages:markets" => gettext_noop("A source of exchange rates"),
    "commerce:languages:texts" => gettext_noop("Texts to translate"),
    "commerce:reports:kinds" => gettext_noop("A report"),
    "commerce:reports:splits" => gettext_noop("A way to split a report"),
    "commerce:live:events" => gettext_noop("A line of the live view"),
    "commerce:live:boxes" => gettext_noop("A box of the live view"),
    "commerce:emails:kinds" => gettext_noop("An email the store sends"),
    "commerce:emails:words" => gettext_noop("A word in the text of an email"),
    "commerce:emails:channels" => gettext_noop("A way to write to a buyer"),
    "commerce:fields:kinds" => gettext_noop("A kind of custom field"),
    "commerce:fields:records" => gettext_noop("A record with custom fields"),
    "commerce:rules:parts" => gettext_noop("A part of an automatic rule"),
    "commerce:io:formats" => gettext_noop("A file format"),
    "commerce:io:sources" => gettext_noop("A source to import from"),
    "commerce:plan:meters" => gettext_noop("A meter of the plan")
  }

  @questions %{
    "commerce:product:before_publish" => gettext_noop("Before a product goes live"),
    "commerce:product:before_delete" => gettext_noop("Before a product is deleted"),
    "commerce:product:before_show" => gettext_noop("Before a visitor sees a product"),
    "commerce:collection:before_delete" => gettext_noop("Before a collection is deleted"),
    "commerce:stock:before_move" => gettext_noop("Before a person changes the stock"),
    "commerce:cart:before_add" => gettext_noop("Before something goes into a cart"),
    "commerce:checkout:before_start" => gettext_noop("Before a checkout begins"),
    "commerce:order:before_place" => gettext_noop("Before an order is placed"),
    "commerce:order:before_step" => gettext_noop("Before an order reaches a step"),
    "commerce:order:before_change" =>
      gettext_noop("Before an order is held, let go or cancelled"),
    "commerce:order:before_refund" => gettext_noop("Before money of an order goes back"),
    "commerce:refund:before_send" => gettext_noop("Before a refund is sent"),
    "commerce:tax:before_calculate" => gettext_noop("Before the tax is worked out"),
    "commerce:return:before_accept" => gettext_noop("Before a return is accepted"),
    "commerce:shipment:before_label" => gettext_noop("Before a label is bought"),
    "commerce:discount:before_apply" => gettext_noop("Before a discount takes money off"),
    "commerce:customer:before_merge" => gettext_noop("Before two buyers become one"),
    "commerce:search:before_query" => gettext_noop("Before the shop is searched"),
    "commerce:email:before_send" => gettext_noop("Before an email leaves"),
    "commerce:fields:before_save" => gettext_noop("Before custom fields are saved"),
    "commerce:io:before_import" => gettext_noop("Before a file is imported"),
    "commerce:io:before_export" => gettext_noop("Before a file is exported"),
    "commerce:extend:before_switch_off" =>
      gettext_noop("Before a plugin is turned off in a store"),
    "commerce:store:before_create" => gettext_noop("Before a site becomes a store"),
    "commerce:store:before_pause" => gettext_noop("Before a store stops selling"),
    "commerce:store:before_close" => gettext_noop("Before a store is closed"),
    "commerce:plan:before_change" => gettext_noop("Before the plan is changed")
  }

  @notices %{
    "commerce:product:created" => gettext_noop("A product was made"),
    "commerce:product:updated" => gettext_noop("A product was changed"),
    "commerce:product:published" => gettext_noop("A product went live"),
    "commerce:product:deleted" => gettext_noop("A product was deleted"),
    "commerce:collection:created" => gettext_noop("A collection was made"),
    "commerce:collection:updated" => gettext_noop("A collection was changed"),
    "commerce:collection:deleted" => gettext_noop("A collection was deleted"),
    "commerce:stock:moved" => gettext_noop("The stock of a variant changed"),
    "commerce:stock:ran_low" => gettext_noop("A variant runs low or is sold out"),
    "commerce:stock:came_back" => gettext_noop("A variant is back in stock"),
    "commerce:stock:back_for_buyer" => gettext_noop("A buyer waits to hear that it is back"),
    "commerce:stock:confirm_buyer" => gettext_noop("A buyer asked to be told when it is back"),
    "commerce:cart:left" => gettext_noop("A cart was left"),
    "commerce:checkout:paid" => gettext_noop("A checkout was paid"),
    "commerce:payment:accepted" => gettext_noop("A person accepted a late payment"),
    "commerce:order:placed" => gettext_noop("An order was placed"),
    "commerce:order:paid" => gettext_noop("An order was paid"),
    "commerce:order:changed" => gettext_noop("An order was held, let go or cancelled"),
    "commerce:order:step_done" => gettext_noop("An order reached a step"),
    "commerce:order:refunded" => gettext_noop("Money of an order went back"),
    "commerce:refund:sent" => gettext_noop("A refund was sent"),
    "commerce:payout:paid" => gettext_noop("A payout reached the bank"),
    "commerce:payout:failed" => gettext_noop("A payout failed"),
    "commerce:return:asked" => gettext_noop("A buyer asked to send something back"),
    "commerce:return:received" => gettext_noop("A return arrived"),
    "commerce:shipment:moved" => gettext_noop("A parcel moved"),
    "commerce:shipment:changed" => gettext_noop("A parcel has another courier or number"),
    "commerce:shipment:quiet" => gettext_noop("Nothing was heard of a parcel for too long"),
    "commerce:customer:erased" => gettext_noop("A buyer was erased"),
    "commerce:segment:joined" => gettext_noop("A buyer joined a segment"),
    "commerce:segment:left" => gettext_noop("A buyer left a segment"),
    "commerce:store:created" => gettext_noop("A store was made"),
    "commerce:store:opened" => gettext_noop("A store opened"),
    "commerce:store:paused" => gettext_noop("A store stopped selling"),
    "commerce:store:closed" => gettext_noop("A store was closed"),
    "commerce:plan:changed" => gettext_noop("The plan was changed")
  }

  @parts %{
    panel: gettext_noop("A card on {$page}"),
    section: gettext_noop("A section of {$page}"),
    fact: gettext_noop("A line on {$page}"),
    filter: gettext_noop("A filter on {$page}"),
    bulk_action: gettext_noop("An action for the picked rows of {$page}"),
    column: gettext_noop("A column on {$page}"),
    header_action: gettext_noop("A button at the top of {$page}"),
    tab: gettext_noop("A tab on {$page}")
  }

  # The pages that are not there yet have no entry in the menu to take their name from.
  @pages %{
    "commerce.overview" => gettext_noop("Overview"),
    "commerce.shipment" => gettext_noop("One shipment"),
    "commerce.returns" => gettext_noop("Returns"),
    "commerce.return" => gettext_noop("One return"),
    "commerce.carts" => gettext_noop("Abandoned carts"),
    "commerce.cart" => gettext_noop("One cart"),
    "commerce.emails" => gettext_noop("Emails"),
    "commerce.stores" => gettext_noop("Stores"),
    "commerce.store" => gettext_noop("One store"),
    "commerce.zone" => gettext_noop("One zone"),
    "commerce.provider" => gettext_noop("One provider")
  }

  @not_yet ~w(
    commerce:overview:cards commerce:overview:needs commerce:shipment:actions commerce:shipment:side
    commerce:returns:filters commerce:return:actions commerce:return:money commerce:return:side
    commerce:carts:recovery commerce:cart:actions commerce:cart:side
    commerce:stores:columns commerce:store:cards commerce:mobile:tabs commerce:mobile:return
    commerce:mobile:cart commerce:mobile:customer commerce:mobile:discount commerce:mobile:couriers
    commerce:mobile:providers commerce:mobile:plugin
    commerce:returns:reasons commerce:returns:ways commerce:payments:providers commerce:payouts:exports
    commerce:reports:kinds commerce:reports:splits commerce:live:events commerce:live:boxes
    commerce:fields:records
    commerce:io:formats commerce:io:sources commerce:plan:meters
    commerce:cart:before_add commerce:checkout:before_start commerce:refund:before_send
    commerce:return:before_accept commerce:shipment:before_label
    commerce:io:before_import commerce:io:before_export
    commerce:store:before_close commerce:plan:before_change
    commerce:cart:left commerce:checkout:paid commerce:refund:sent commerce:payout:paid
    commerce:payout:failed commerce:return:asked commerce:return:received commerce:shipment:moved
    commerce:customer:erased commerce:store:closed commerce:plan:changed
  )

  @words @lists |> Map.merge(@questions) |> Map.merge(@notices)

  @doc "Every name, each once: the places, the lists, the questions and the notices."
  @spec all() :: [String.t()]
  def all, do: Events.places() ++ Events.lists() ++ Events.questions() ++ Events.notices()

  @doc "Whether Commerce asks, tells, reads or draws it already."
  @spec now?(String.t()) :: boolean()
  def now?(name), do: name not in @not_yet

  @doc "What sort of name it is, or nil for one that is none of Commerce's."
  @spec sort(String.t()) :: sort() | nil
  def sort(name) do
    cond do
      name in Events.places() -> :place
      is_map_key(@lists, name) -> :list
      is_map_key(@questions, name) -> :question
      is_map_key(@notices, name) -> :notice
      true -> nil
    end
  end

  @doc "What it is for, in the reader's words, and the name itself for one that is none of Commerce's."
  @spec words(String.t()) :: String.t()
  def words(name) do
    case Events.place(name) do
      {:ok, %{page: page, kind: kind}} -> said(@parts[kind], page: page_name(page))
      :error -> said(Map.get(@words, name, name))
    end
  end

  @doc "The name of the page a place is on."
  @spec page_name(String.t()) :: String.t()
  def page_name(page) do
    case entry(page) do
      %{label: label} -> said(label)
      nil -> said(Map.get(@pages, page, page))
    end
  end

  @doc "Where the page of a place opens, or nothing while it is not there or shows one record."
  @spec page_path(String.t()) :: String.t() | nil
  def page_path(page) do
    case entry(page) do
      %{path: path} -> if(path =~ ":", do: nil, else: path)
      nil -> nil
    end
  end

  @doc "What a plugin may do there, in a sentence."
  @spec may(String.t()) :: String.t()
  def may(name) do
    case sort(name) do
      :question -> may_change(Events.changes(name))
      :notice -> gettext("It hears of it. What it does cannot undo what happened.")
      :list -> gettext("It adds one more to the list.")
      _place -> gettext("It draws its own piece there.")
    end
  end

  defp may_change([]), do: gettext("It can stop it, with a reason the person reads.")
  defp may_change(_keys), do: gettext("It can change what is asked, or stop it with a reason.")

  defp entry(page), do: Enum.find(SidebarMenu.items(), &(&1.key == page))

  defp said(text, bindings \\ []),
    do: Gettext.dgettext(MishkaCmsCore.Gettext, "default", text, Map.new(bindings))
end
