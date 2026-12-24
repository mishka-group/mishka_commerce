# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.WayInfo do
  @moduledoc """
  A way to pay as a page shows it: the store's row (`MishkaCommerce.Pay.Way`) with the words of its plugin
  (`MishkaCommerce.Plugin.PayWay`) and what the store's connection says.
  """

  use GuardedStruct

  alias MishkaCommerce.Pay.Keys
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaPay.Provider

  guardedstruct do
    field :key, String.t(), enforce: true, doc: "What names it at the checkout: `stripe:card`."
    field :provider, String.t(), enforce: true
    field :method, String.t()
    field :label, String.t(), enforce: true

    field :held_label, String.t(),
      enforce: true,
      doc: "The label for a seller who holds the money already."

    field :summary, String.t()
    field :icon, String.t(), default: "card"
    field :by_hand, boolean(), default: false, doc: "Whether a person of the store marks it paid."
    field :key_set, atom(), doc: "The set of keys its next checkout uses."
    field :buyer_text, String.t(), doc: "What the buyer is told."
  end

  @doc """
  Describes `row` for the buyer, or answers nil when its plugin is off here or gone. A provider nobody described has its own page; one
  whose plugin the store turned off has nothing.
  """
  @spec of(struct(), struct() | nil) :: t() | nil
  def of(%{provider: provider, method: method} = row, connection) do
    case {PayWay.find(provider, method, row.site_id), method} do
      {{:ok, plugin}, _method} ->
        build(row, connection, plugin.info())

      {:unknown, nil} ->
        if !PayWay.described?(provider), do: build(row, connection, own_page(provider))

      _off_or_gone ->
        nil
    end
  end

  defp own_page(provider) do
    %{
      label: Provider.label_of(provider),
      held_label: nil,
      summary: nil,
      icon: "card",
      by_hand: Keys.by_hand?(provider),
      buyer_text: nil
    }
  end

  defp build(row, connection, way) do
    said = Map.take(way, [:label, :summary, :icon, :by_hand])

    {:ok, info} =
      said
      |> Map.merge(%{
        key: key(row),
        held_label: way.held_label || way.label,
        provider: row.provider,
        method: row.method,
        key_set: connection && connection.mode,
        buyer_text: row.buyer_text || way.buyer_text
      })
      |> builder()

    info
  end

  @doc "The name of a row at the checkout."
  @spec key(%{:provider => String.t(), :method => String.t() | nil, optional(atom()) => any()}) ::
          String.t()
  def key(%{provider: provider, method: nil}), do: provider
  def key(%{provider: provider, method: method}), do: "#{provider}:#{method}"
end
