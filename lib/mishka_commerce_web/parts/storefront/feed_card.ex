# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Storefront.FeedCard do
  @moduledoc """
  One product feed on the page Storefront: whether it is handed out, its address, when it was built, how many products are in it
  and which were left out and why (`MishkaCommerce.Storefront.Feeds`).
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Storefront.{Feeds, PlainFeed}
  alias MishkaCommerceWeb.{Components, Design}
  alias Phoenix.LiveView.JS

  @doc "What the card draws of `{plugin, row}` of a store that has `all` products on sale."
  @spec entry({module(), struct()}, String.t(), non_neg_integer()) :: map()
  def entry({plugin, feed}, site_id, all) do
    info = plugin.info()

    %{
      key: info.key,
      id: "commerce-feed-" <> String.replace(info.key, ~r/[^a-z0-9]+/i, "-"),
      name: info.label,
      who: info.summary,
      own?: plugin == PlainFeed,
      on?: Feeds.on?(site_id, info.key),
      address: Feeds.address(site_id, info.key),
      waiting?: waiting?(feed),
      facts: feed,
      out: feed.left_out |> Map.values() |> Enum.sum(),
      all: all
    }
  end

  @doc "Whether it is asked for and not built yet."
  @spec waiting?(struct()) :: boolean()
  def waiting?(%{built_at: nil}), do: true
  def waiting?(%{asked_at: nil}), do: false
  def waiting?(%{asked_at: asked, built_at: built}), do: DateTime.after?(asked, built)

  attr(:feed, :map, required: true)
  attr(:products?, :boolean, required: true, doc: "whether the reader may open a product")

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <article id={@feed.id} data-testid={@feed.id} aria-labelledby={@feed.id <> "-name"}>
      <Components.block class="px-3.5 py-3">
        <div class="flex items-center gap-[11px]">
          <Components.tile icon="link" tone={(@feed.on? && :info) || :mute} size={34} />
          <div class="min-w-0 flex-1">
            <div class="flex flex-wrap items-center gap-1.5">
              <h3 id={@feed.id <> "-name"} class="m-0 text-[13px] font-bold text-[#17161a]">
                {@feed.name}
              </h3>
              <Components.chip :if={@feed.own?}>{gettext("Part of Commerce")}</Components.chip>
              <Components.chip :if={!@feed.own?} plugin icon="puzzle">
                {gettext("From a plugin")}
              </Components.chip>
              <Components.pill entry={pill(@feed)} testid={@feed.id <> "-state"} />
            </div>
            <p class="m-0 text-[11.5px] font-medium text-[#6f6d68]">{@feed.who}</p>
          </div>
          <Components.toggle
            on={@feed.on?}
            label={gettext("Hand out {$feed}", feed: @feed.name)}
            phx-click="feed_switch"
            phx-value-key={@feed.key}
          />
        </div>

        <div class={["mt-2.5 flex flex-col gap-2.5", @feed.on? || "opacity-60"]}>
          <div class="flex items-center gap-2 rounded-[9px] border border-[#ecebe6] bg-white py-1.5 ps-[11px] pe-1.5 max-[640px]:flex-wrap">
            <span
              dir="ltr"
              title={@feed.address}
              class={[
                "min-w-0 flex-1 truncate text-start text-[11px] text-[#3a382f] max-[640px]:basis-full",
                Components.mono_font()
              ]}
            >
              {@feed.address}
            </span>
            <Components.action_button
              variant={:small}
              icon="copy"
              phx-click={copy(@feed)}
              data-testid={@feed.id <> "-copy"}
            >
              {gettext("Copy")}
            </Components.action_button>
            <Components.action_button
              variant={:small}
              icon="refresh"
              phx-click="feed_build"
              phx-value-key={@feed.key}
              data-testid={@feed.id <> "-build"}
            >
              {gettext("Build it now")}
            </Components.action_button>
          </div>

          <div class="grid grid-cols-3 gap-2.5 max-[640px]:grid-cols-1">
            <.fact label={gettext("Last built")} value={built(@feed)} note={built_note(@feed)} />
            <.fact
              label={gettext("Products in it")}
              value={
                gettext("{$count} of {$all}",
                  count: @feed.facts.count,
                  all: @feed.all
                )
              }
              note={gettext("of the products on sale")}
            />
            <.fact
              label={gettext("Left out")}
              value={Localized.number(@feed.out)}
              note={left_out(@feed)}
              tone={(@feed.out > 0 && :warn) || :mute}
            />
          </div>

          <div
            :if={@feed.facts.examples != []}
            class="flex flex-wrap items-center gap-1.5 border-t border-[#ecebe6] pt-2.5"
          >
            <span class="text-[10.5px] font-bold text-[#6f6d68]">{gettext("Left out")}</span>
            <%= for %{"id" => id, "name" => name, "why" => why} <- @feed.facts.examples do %>
              <.link
                :if={@products?}
                navigate={"/admin/dashboard/commerce/products/#{id}"}
                class="rounded-[7px] border border-[#f1dfae] bg-[#fdf3dc] px-2 py-0.5 text-[11px] font-bold text-[#8a5a00] no-underline hover:underline max-[640px]:py-3"
              >
                {name}: {why(why)}
              </.link>
              <span
                :if={!@products?}
                class="rounded-[7px] border border-[#f1dfae] bg-[#fdf3dc] px-2 py-0.5 text-[11px] font-bold text-[#8a5a00]"
              >
                {name}: {why(why)}
              </span>
            <% end %>
          </div>

          <p
            :if={@feed.own? and @feed.facts.no_barcode > 0}
            class="m-0 text-[11.5px] font-medium text-[#6f6d68]"
          >
            {gettext(
              ".input {$count :number}\n.match $count\none {{{$count} product in it has no barcode. That is fine here; a shopping search or a price comparison may leave it out.}}\n* {{{$count} products in it have no barcode. That is fine here; a shopping search or a price comparison may leave them out.}}",
              count: @feed.facts.no_barcode
            )}
          </p>
        </div>
      </Components.block>
    </article>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :string, required: true)
  attr(:note, :string, required: true)
  attr(:tone, :atom, default: :mute)

  defp fact(assigns) do
    ~H"""
    <div>
      <div class="text-[10.5px] font-bold text-[#6f6d68]">{@label}</div>
      <div class={[
        "mt-0.5 text-[15px] font-semibold",
        Components.space_font(),
        (@tone == :warn && "text-[#8a5a00]") || "text-[#17161a]"
      ]}>
        {@value}
      </div>
      <div class="text-[11px] font-medium text-[#6f6d68]">{@note}</div>
    </div>
    """
  end

  defp copy(%{id: id, address: address, key: key}) do
    JS.dispatch("mishka:copy", to: "##{id}", detail: %{text: address})
    |> JS.push("feed_copied", value: %{key: key})
  end

  defp pill(%{on?: false}), do: Design.pill(:mute, gettext("Off"))
  defp pill(%{facts: %{failed: true}}), do: Design.pill(:bad, gettext("Failed"))
  defp pill(_on), do: Design.pill(:ok, gettext("On"))

  defp built(%{facts: %{built_at: nil}}), do: gettext("Not built yet")
  defp built(%{facts: %{built_at: at}}), do: Localized.ago(at)

  defp built_note(%{facts: %{failed: true}}),
    do: gettext("The last try failed, so the file before it is handed out.")

  defp built_note(%{waiting?: true, on?: true}), do: gettext("it is built within a minute")
  defp built_note(_feed), do: gettext("again every hour and after a change")

  defp left_out(%{out: 0}), do: gettext("every product fits")

  defp left_out(%{facts: %{left_out: reasons}}) do
    reasons
    |> Enum.sort_by(&(-elem(&1, 1)))
    |> Enum.map(fn {why, count} -> kept_out(why, count) end)
    |> Localized.list()
  end

  defp kept_out("no_page", count),
    do:
      gettext("{$count} no page to link to: the page Product is missing or not shown",
        count: count
      )

  defp kept_out("no_photo", count), do: gettext("{$count} no photo", count: count)
  defp kept_out("no_price", count), do: gettext("{$count} no price", count: count)
  defp kept_out("no_barcode", count), do: gettext("{$count} no barcode", count: count)
  defp kept_out("no_sku", count), do: gettext("{$count} no SKU", count: count)

  defp kept_out(_other, count), do: gettext("{$count} this feed cannot take", count: count)

  defp why("no_page"), do: gettext("no page to link to: the page Product is missing or not shown")
  defp why("no_photo"), do: gettext("no photo")
  defp why("no_price"), do: gettext("no price")
  defp why("no_barcode"), do: gettext("no barcode")
  defp why("no_sku"), do: gettext("no SKU")
  defp why(_other), do: gettext("this feed cannot take it")
end
