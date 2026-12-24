# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.Preview do
  @moduledoc """
  "How it looks" on the page Custom fields: the fields of one kind of record on a real record of the store, as the team fills them in
  and as a buyer reads them.

      Preview.look(:product, nil, user)
      #=> %{choices: [{"Mug", id}], id: id, name: "Mug", href: "/admin/…", team: [...], shop: [...], filters: ["Glaze"]}

  It reads the records as `user`, so who may not see orders sees none here.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Custom.{Carriers, Field, Fields, LookAt}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Parts.Custom.FieldWords

  @most 40
  @shown_to_buyers %{order: [:shop, :mail]}

  @doc "What the card shows: the record `id`, or the one that has the most values."
  @spec look(atom(), String.t() | nil, map()) :: map()
  def look(record, id, %{site_id: site_id} = user) do
    language = Languages.primary(site_id)
    records = records(record, language, user)

    seen =
      Enum.find(records, &(&1.id == id)) ||
        Enum.max_by(records, &map_size(&1.custom), fn -> nil end)

    fields = Fields.of(record, site_id)

    Map.merge(
      %{
        record: record,
        choices: Enum.map(records, &{name(record, &1), &1.id}),
        filters: for(field <- fields, offered?(field), do: field.name)
      },
      seen(seen, record, fields, site_id)
    )
  end

  defp offered?(%{record: record, places: places, kind: kind}) do
    record in [:product, :variant] and kind in ["choice", "yes_no"] and :shop in places and
      :filter in places
  end

  defp seen(nil, _record, _fields, _site_id),
    do: %{id: nil, name: nil, href: nil, team: [], shop: []}

  defp seen(%{id: id} = seen, record, fields, site_id) do
    reader = Gettext.get_locale(MishkaCmsCore.Gettext)
    %{^id => shown} = Fields.shown([seen], record, nil, site_id, reader)
    said = Map.new(shown, &{&1.key, &1})
    languages = Languages.site(site_id)
    buyers = Map.get(@shown_to_buyers, record, [:shop])

    %{
      id: id,
      name: name(record, seen),
      href: href(record, seen),
      team:
        for field <- fields, :editor in field.places or field.needed do
          %{
            key: field.key,
            name: field.name,
            needed: field.needed,
            switch?: field.kind == "yes_no",
            on?: get_in(said, [field.key, :value]) == true,
            said: get_in(said, [field.key, :said]),
            languages: if(field.translated and field.kind == "text", do: languages, else: [])
          }
        end,
      shop:
        for %{key: key} = field <- fields,
            places = Enum.filter(buyers, &(&1 in field.places)),
            places != [],
            is_map_key(said, key) do
          %{
            key: key,
            name: Field.name(field, reader),
            said: said[key].said,
            where:
              if(record == :order,
                do: Enum.map_join(places, " · ", &FieldWords.place(&1, record))
              )
          }
        end
    }
  end

  defp records(record, language, user) do
    scope = Reader.opts(user)

    record
    |> Carriers.resource()
    |> Ash.Query.for_read(:read, %{}, scope)
    |> Ash.Query.unset(:sort)
    |> Ash.Query.sort(id: :desc)
    |> Ash.Query.limit(@most)
    |> Ash.Query.load(named(record, language))
    |> Ash.read()
    |> case do
      {:ok, %{results: records}} -> held(records)
      {:ok, records} -> held(records)
      {:error, _not_theirs} -> []
    end
  end

  defp held(records), do: Enum.filter(records, &(is_map(&1.custom) and not is_struct(&1.custom)))

  defp named(:product, language), do: [name_in: %{language: language}]

  defp named(:variant, language),
    do: [name_in: %{language: language}, options_label: %{language: language}]

  defp named(_record, _language), do: []

  defp name(:product, %{name_in: name}), do: name

  defp name(:variant, %{name_in: name, options_label: "" <> label}) when label != "",
    do: gettext("{$product}, {$variant}", product: name, variant: label)

  defp name(:variant, %{name_in: name}), do: name
  defp name(:order, %{number: number}), do: number
  defp name(_customer_or_collection, %{name: name}), do: name

  defp href(:product, %{id: id}), do: "/admin/dashboard/commerce/products/#{id}/edit"
  defp href(:variant, %{product_id: id}), do: "/admin/dashboard/commerce/products/#{id}/edit"
  defp href(:order, %{id: id}), do: "/admin/dashboard/commerce/orders/#{id}"
  defp href(:customer, %{id: id}), do: "/admin/dashboard/commerce/customers/#{id}"
  defp href(:collection, %{id: id}), do: "/admin/dashboard/commerce/collections/#{id}"

  attr(:look, :map, required: true, doc: "`look/3`")
  attr(:user, :any, required: true)
  attr(:socket, :any, required: true)

  @doc "The card."
  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    assigns = assign(assigns, :resource, LookAt)

    ~H"""
    <Components.card
      title={gettext("How it looks")}
      sub={sub(@look.record)}
      testid="commerce-fields-preview"
    >
      <:tools :if={@look.choices != []}>
        <div class="w-[230px] max-[640px]:w-full">
          <.live_component
            module={MishkaGervaz.Form.Web.Live}
            id={"commerce-fields-look-#{@look.record}"}
            resource={@resource}
            current_user={@user}
            submit={:external}
            defaults={%{choices: @look.choices, record_id: @look.id}}
          />
        </div>
      </:tools>
      <p :if={!@look.id} class="m-0 text-[12.5px] font-medium text-[#6f6d68]">{none(@look.record)}</p>
      <div :if={@look.id} class="grid grid-cols-2 items-start gap-3.5 max-[760px]:grid-cols-1">
        <.panel icon="edit" title={team(@look.record)} testid="commerce-fields-preview-team">
          <:link>
            <.link
              navigate={path(@socket, @look.href)}
              class="text-[11.5px] font-bold text-[#4f4bcc] no-underline"
            >
              {gettext("Open it")}
            </.link>
          </:link>
          <div class="text-[10.5px] font-bold text-[#6f6d68]">{gettext("Custom fields")}</div>
          <div :for={row <- @look.team} class="mt-[11px]" data-key={row.key}>
            <div class="flex flex-wrap items-center gap-1.5">
              <bdi class="text-[11.5px] font-bold text-[#3a382f]">{row.name}</bdi>
              <span
                :if={row.needed}
                title={gettext("Needed")}
                class="text-[11px] font-extrabold text-[#b3445c]"
              >
                *
              </span>
              <span
                :for={language <- row.languages}
                class="rounded-[5px] bg-[#f2f1ec] px-[5px] text-[9.5px] font-extrabold text-[#5c5a54] uppercase"
              >
                {language}
              </span>
            </div>
            <div :if={row.switch?} class="mt-[5px] flex h-[30px] items-center gap-[9px]">
              <span class={[
                "relative h-5 w-[34px] flex-none rounded-full",
                if(row.on?, do: "bg-[#5b57d6]", else: "bg-[#d9d6ce]")
              ]}>
                <span class={[
                  "absolute top-0.5 size-4 rounded-full bg-white",
                  if(row.on?, do: "end-0.5", else: "start-0.5")
                ]}></span>
              </span>
              <span class="text-xs font-semibold text-[#3a382f]">{row.said || gettext("Not answered")}</span>
            </div>
            <div
              :if={!row.switch?}
              class={[
                "mt-[5px] min-h-9 rounded-[10px] border border-[#ecebe6] bg-white px-[11px] py-[7px] text-xs font-medium [overflow-wrap:anywhere]",
                if(row.said, do: "text-[#17161a]", else: "text-[#76736c]")
              ]}
            >
              <bdi>{row.said || gettext("No value yet")}</bdi>
            </div>
          </div>
          <Components.block :if={@look.team == []} class="mt-[11px] px-3.5 py-3">
            <span class="text-xs font-medium text-[#6f6d68]">
              {gettext("No field shows here. Pick this place in the form of a field.")}
            </span>
          </Components.block>
        </.panel>
        <.panel icon="store" title={shop(@look.record)} testid="commerce-fields-preview-shop">
          <bdi class="block text-[17px] font-semibold [overflow-wrap:anywhere] text-[#17161a]">{@look.name}</bdi>
          <div :if={@look.shop != []} class="mt-3 flex flex-col">
            <div
              :for={row <- @look.shop}
              class="grid grid-cols-[110px_minmax(0,1fr)] gap-2.5 border-0 border-t border-solid border-[#f0efea] py-[7px]"
              data-key={row.key}
            >
              <span class="min-w-0">
                <bdi class="block text-[11.5px] font-medium text-[#6f6d68]">{row.name}</bdi>
                <span :if={row.where} class="block text-[10.5px] font-medium text-[#76736c]">{row.where}</span>
              </span>
              <bdi class="text-xs font-semibold [overflow-wrap:anywhere] text-[#17161a]">{row.said}</bdi>
            </div>
          </div>
          <Components.block :if={@look.shop == []} class="mt-3 px-3.5 py-3">
            <span class="text-xs font-medium text-[#6f6d68]">
              {gettext("A buyer sees none of these fields on this record.")}
            </span>
          </Components.block>
          <div
            :if={@look.filters != []}
            class="mt-3 border-0 border-t border-solid border-[#f0efea] pt-[11px]"
          >
            <div class="text-[11px] font-bold text-[#6f6d68]">{gettext("Filters of the shop")}</div>
            <div class="mt-1.5 flex flex-wrap gap-1.5">
              <span
                :for={filter <- @look.filters}
                class="inline-flex items-center gap-[5px] rounded-full border border-[#ecebe6] bg-white px-2.5 py-1 text-[11px] font-bold text-[#3a382f]"
              >
                <bdi>{filter}</bdi><Components.glyph name="chevd" size={11} />
              </span>
            </div>
          </div>
        </.panel>
      </div>
    </Components.card>
    """
  end

  attr(:icon, :string, required: true)
  attr(:title, :string, required: true)
  attr(:testid, :string, required: true)
  slot(:link)
  slot(:inner_block, required: true)

  defp panel(assigns) do
    ~H"""
    <div
      class="min-w-0 overflow-hidden rounded-[14px] border border-[#ecebe6]"
      data-testid={@testid}
    >
      <div class="flex items-center justify-between gap-2.5 border-0 border-b border-solid border-[#f0efea] bg-[#faf9f6] px-3.5 py-2.5">
        <span class="flex min-w-0 items-center gap-[7px] text-xs font-bold text-[#3a382f]">
          <Components.glyph name={@icon} size={13} class="flex-none" />
          <span class="truncate">{@title}</span>
        </span>
        {render_slot(@link)}
      </div>
      <div class="p-3.5">{render_slot(@inner_block)}</div>
    </div>
    """
  end

  defp sub(:product),
    do:
      gettext(
        "The fields on a real product: what the team fills in, and what the buyer reads on its page."
      )

  defp sub(:variant),
    do: gettext("The fields on one variant of a real product. Each variant has its own value.")

  defp sub(:order),
    do:
      gettext(
        "The fields on a real order: what the team sees on it, and what the buyer reads on their order page and in the emails."
      )

  defp sub(:customer),
    do:
      gettext(
        "The fields on a real customer: on their page for the team, and on their account page."
      )

  defp sub(:collection),
    do: gettext("The fields on a real collection: in its editor, and on its page in the shop.")

  defp team(record) when record in [:product, :variant], do: gettext("In the product editor")
  defp team(:order), do: gettext("On the order page, for the team")
  defp team(:customer), do: gettext("On the customer page, for the team")
  defp team(:collection), do: gettext("In the collection editor")

  defp shop(:product), do: gettext("On the shop page")
  defp shop(:variant), do: gettext("On the shop page, with this variant picked")
  defp shop(:order), do: gettext("On the order page of the buyer and in the emails")
  defp shop(:customer), do: gettext("On the account page of the buyer")
  defp shop(:collection), do: gettext("On the collection page")

  defp none(:order), do: gettext("There is no order here that you may see.")
  defp none(:customer), do: gettext("There is no customer here that you may see.")
  defp none(:collection), do: gettext("There is no collection here that you may see.")
  defp none(_product), do: gettext("There is no product here that you may see.")
end
