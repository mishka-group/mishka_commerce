# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.CurrencyCard do
  @moduledoc """
  One currency on the Money card (`MishkaCommerce.Store.ShownCurrency` in
  `MishkaCommerceWeb.Templates.Gallery`): its code, a price of the store as a visitor reads it, the rate with where it
  is from, what the example comes to before it is rounded, and its switch. One without a rate says so, since visitors
  do not see it.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerce.Plugin.Market
  alias MishkaCommerce.Plugins
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.Rate
  alias MishkaCommerceWeb.Templates.Parts

  @doc "What the card draws of a currency."
  @spec entry(map(), map()) :: map()
  def entry(%{code: code, on: on} = currency, _state) do
    %{base: base, used: used, example: example} = currency.__metadata__.shown

    %{
      code: code,
      on: on,
      name: Money.currency_name(code),
      price: example && Money.format(example.shown),
      rounded: example && rounded(example),
      rate: used && "1 #{base} = #{Rate.written(used.rate)} #{code}",
      from: from(used, currency.site_id)
    }
  end

  defp rounded(%{comes_to: same, shown: same}), do: nil

  defp rounded(%{price: price, comes_to: %{minor: exact} = comes_to, shown: %{minor: shown}}) do
    said = [price: Money.format(price), exact: Money.format(comes_to)]

    case shown > exact do
      true -> gettext("{$price} comes to {$exact}, rounded up for visitors.", said)
      false -> gettext("{$price} comes to {$exact}, rounded for visitors.", said)
    end
  end

  defp from(nil, _site_id), do: gettext("No rate yet, so visitors do not see it.")
  defp from(%{by: :typed, at: at}, _site_id), do: gettext("set by hand {$ago}", ago: ago(at))

  defp from(%{by: key, at: at}, site_id) do
    name =
      case Plugins.fetch(Market, key, site_id) do
        {:ok, plugin} -> plugin.info().label
        :error -> key
      end

    case at do
      nil -> gettext("from {$provider}", provider: name)
      at -> gettext("from {$provider}, {$ago}", provider: name, ago: ago(at))
    end
  end

  defp ago(at), do: Localized.ago(at)

  @doc "The switch of a currency."
  @spec switch(map()) :: map()
  def switch(%{id: id, code: code, on: on}),
    do: %{id: id, on: on, label: gettext("Show prices in {$code}", code: code)}

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty, do: gettext("Add a currency, and visitors can read the prices in it.")

  @spec card(map()) :: Phoenix.LiveView.Rendered.t()
  def card(assigns) do
    ~H"""
    <div
      id={@id}
      class={[
        "flex flex-wrap items-center gap-3 rounded-xl border border-[#ecebe6] px-3.5 py-2.5",
        (@entry.on && "bg-[#faf9f6]") || "bg-white"
      ]}
      data-testid={"commerce-currency-#{@entry.code}"}
    >
      <span
        aria-hidden="true"
        class={[
          "flex size-[34px] flex-none items-center justify-center rounded-[10px] border border-[#ecebe6] bg-white text-[10.5px] font-bold text-[#3a382f]",
          Components.mono_font()
        ]}
      >
        {@entry.code}
      </span>
      <div class="min-w-0 flex-[1_1_170px]">
        <div class="text-[12.5px] font-bold text-[#17161a]">{@entry.price || @entry.name}</div>
        <div class="text-[11px] font-medium text-[#6f6d68]">
          <span :if={@entry.rate}><bdi dir="ltr">{@entry.rate}</bdi>, </span>
          <span class={!@entry.rate && "font-semibold text-[#8a5a00]"}>{@entry.from}</span>
        </div>
        <div :if={@entry.rounded} class="text-[11px] font-medium text-[#6f6d68]">
          {@entry.rounded}
        </div>
      </div>
      <Parts.row_buttons
        :if={@table.actions?}
        table={@table}
        record={@record}
        class="ms-auto flex-none justify-end [&_.lbl]:sr-only [&_button:not([role=switch])]:size-8 [&_button:not([role=switch])]:justify-center [&_button:not([role=switch])]:p-0 max-[640px]:[&_button:not([role=switch])]:size-11"
      />
    </div>
    """
  end
end
