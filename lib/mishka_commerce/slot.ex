# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Slot do
  @moduledoc """
  A part a plugin draws on a page of Commerce, at one of its places
  (`MishkaCommerce.Events.places/0`): a card on an order, a column of the products, a section of the
  settings.

      defmodule MyShop.GiftNote do
        use MishkaCommerce.Slot,
          place: MishkaCommerce.Events.order_side(),
          key: "my_shop.gift_note",
          label: "Gift note",
          summary: "The note the buyer wrote for the present.",
          component: MyShop.GiftNoteCard,
          permissions: ["admin:dashboard:commerce:order"]
      end

  It is a part of the core (`MishkaCmsCoreWeb.Live.Admin.PageParts.Part`, whose fields these are) with
  Commerce's switch: a store that turned the plugin off does not see it. A master on All stores sees
  a part that is on by default. One whose `shown?` fails is left out, and its health says so. Commerce's own parts are made the same way, and
  `MishkaCmsCore.Test.PagePartsCase` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerce.{Events, Failure, Plugin, Plugins}

  guardedstruct using: {__MODULE__, :joins} do
    field :place, String.t(),
      enforce: true,
      validator: {Events, :place_field},
      doc: "The place it is drawn at."

    field :order, integer(),
      default: 100,
      derives: "validate(integer)",
      doc: "Where it sits among the parts of the place, low first."

    field :permissions, list(),
      default: [],
      derives: "validate(list)",
      doc: "Who sees it: holding any of them is enough."

    field :component, module(),
      doc: "The LiveComponent that draws it, given `id`, `part`, `record` and `context`."

    field :render, {module(), atom()}, doc: "Or the function component that does."
    field :count, {module(), atom()}, doc: "The number a tab shows, asked with the page's record."

    field :loads, list(),
      default: [],
      derives: "validate(list)",
      doc: "What the page's read loads."

    field :handle, {module(), atom()}, doc: "What a pressed action runs."

    field :area, String.t(),
      doc:
        "The column of the page, for a place that leaves it open (`commerce:settings:sections`)."

    field :icon, String.t(), doc: "The icon of a button or a menu entry."
    field :tone, atom(), doc: "`:danger` for an action that destroys."

    callback :shown?, [context :: map()], boolean(),
      doc: "Whether it is drawn for this page's actor and store. Always, when not given.",
      optional: true
  end

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts) do
    quote do
      unquote(Plugin.hook(PageParts.event(), opts))

      @impl MishkaInstaller.Event.Hook
      def call(data), do: MishkaCommerce.Slot.join(__MODULE__, data)
    end
  end

  @doc "What a slot's hook answers: its part added, when the page asks for its place."
  @spec join(module(), map()) :: {:reply, map()}
  def join(module, %{page: page, kind: kind, parts: parts, context: context} = data) do
    slot = module.__contract_values__()
    {:ok, place} = Events.place(slot.place)

    case place do
      %{page: ^page, kind: ^kind, area: area} ->
        if Plugins.on?(module, context[:site_id]) and drawn?(module, context),
          do: {:reply, %{data | parts: parts ++ [part(slot, area)]}},
          else: {:reply, data}

      _another ->
        {:reply, data}
    end
  end

  def join(_module, data), do: {:reply, data}

  defp drawn?(module, context) do
    if function_exported?(module, :shown?, 1),
      do: Failure.guarded(module, :shown?, [context]) == {:ok, true},
      else: true
  end

  defp part(slot, area) do
    slot
    |> Map.take(~w(key label order permissions component render count loads handle icon tone)a)
    |> Map.put(:area, area || slot.area)
  end
end
