# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Kinds do
  @moduledoc """
  What a discount gives: the built-in kinds and the plugins' (`MishkaCommerce.Plugin.DiscountKind`). No caller
  asks a plugin itself, so one that raises takes nothing off and breaks no cart and no page.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Amount, Failure, Plugins}
  alias MishkaCommerce.Helpers.Worth
  alias MishkaCommerce.Offers.{Cart, Offer}
  alias MishkaCommerce.Plugin.DiscountKind

  @built_in ["percent", "amount", "buy_x_get_y", "free_delivery"]
  @most 1_000

  @doc "What a store gives with no plugin on."
  @spec built_in() :: [String.t()]
  def built_in, do: @built_in

  @doc "The keys a discount of the store may have."
  @spec keys(String.t()) :: [String.t()]
  def keys(site_id), do: @built_in ++ Enum.map(infos(site_id), & &1.key)

  @doc "How the plugins that are on in a store call what they give."
  @spec infos(String.t()) :: [struct()]
  def infos(site_id), do: Plugins.infos(DiscountKind, site_id)

  @doc "Whose a kind is: its plugin, nil for a built-in one, `:error` for one the store has not on."
  @spec plugin(String.t(), String.t()) :: {:ok, module() | nil} | :error
  def plugin(kind, _site_id) when kind in @built_in, do: {:ok, nil}
  def plugin(kind, site_id), do: Plugins.fetch(DiscountKind, kind, site_id)

  @doc """
  The most one discount may take off as an amount: $1,000, and in another currency about what that is worth
  (`MishkaCommerce.Helpers.Worth`).
  """
  @spec most(String.t()) :: Money.t()
  def most("AED"), do: Amount.of("AED", 4 * @most)
  def most(currency), do: Amount.of(currency, @most * Worth.scale(currency))

  @doc "The struct a kind's own fields are, nil when it has none."
  @spec fields(String.t(), String.t()) :: module() | nil
  def fields(kind, site_id) do
    with {:ok, plugin} when not is_nil(plugin) <- plugin(kind, site_id),
         {:ok, fields} <- Failure.guarded(plugin, :fields, []) do
      fields
    else
      _none -> nil
    end
  end

  @doc "What a seller filled in for a plugin's kind, checked by its own struct, as a plain map to keep."
  @spec cast(String.t(), map(), String.t()) :: {:ok, map()} | {:error, String.t()}
  def cast(kind, data, site_id) do
    with {:ok, plugin} when not is_nil(plugin) <- plugin(kind, site_id),
         {:ok, fields} <- Failure.guarded(plugin, :fields, []) do
      checked(fields, data)
    else
      {:ok, nil} -> {:ok, %{}}
      _off_or_failed -> {:error, dgettext_noop("errors", "needs a kind this store has on")}
    end
  end

  defp checked(nil, _data), do: {:ok, %{}}

  defp checked(fields, data) do
    case fields.builder(data) do
      {:ok, struct} ->
        plain =
          for {key, value} <- Map.from_struct(struct), into: %{}, do: {to_string(key), value}

        {:ok, plain}

      {:error, _errors} ->
        {:error, dgettext_noop("errors", "is not what this kind asks for")}
    end
  end

  @doc "What a plugin's kind takes off each line. One that fails, or answers something else, takes nothing."
  @spec take_off(Offer.t(), [{Cart.Lines.t(), Money.t()}], String.t()) :: %{
          String.t() => Money.t()
        }
  def take_off(%Offer{plugin: plugin, data: data}, lines, currency) do
    case Failure.guarded(plugin, :take_off, [data, lines, currency]) do
      {:ok, {:ok, %{} = off}} -> in_currency(off, currency)
      _failed_or_wrong -> %{}
    end
  end

  defp in_currency(off, currency) do
    for {id, %Money{} = given} <- off,
        %Money{currency: own} = amount <- [Amount.held(given)],
        to_string(own) == currency,
        into: %{},
        do: {id, amount}
  end

  @doc """
  What a discount gives, in a few words: "10% off", "$5.00 off", "Buy 2, get 1 free", "Free delivery".
  """
  @spec gives(map()) :: String.t()
  def gives(%{kind: "percent", percent: percent}) when is_integer(percent),
    do: gettext("{$percent} off", percent: Localized.number(percent / 100, format: :percent))

  def gives(%{kind: "amount", amount: %Money{} = amount}),
    do: gettext("{$amount} off", amount: Amount.words(amount))

  def gives(%{kind: "free_delivery"}), do: gettext("Free delivery")

  def gives(%{kind: "buy_x_get_y", buy_count: buy, get_count: get, percent: percent})
      when is_integer(buy) and is_integer(get) do
    case percent || 100 do
      100 ->
        gettext("Buy {$buy}, get {$get} free", buy: buy, get: get)

      percent ->
        gettext("Buy {$buy}, get {$get} at {$percent} off",
          buy: buy,
          get: get,
          percent: Localized.number(percent / 100, format: :percent)
        )
    end
  end

  def gives(%{kind: kind, site_id: site_id, currency: currency} = discount)
      when kind not in @built_in and is_binary(site_id) do
    with {:ok, plugin} when not is_nil(plugin) <- plugin(kind, site_id),
         {:ok, words} when is_binary(words) <-
           Failure.guarded(plugin, :words, [discount.data, currency]) do
      words
    else
      _off_or_failed -> gettext("Nothing: its plugin is off")
    end
  end

  def gives(_not_filled_in), do: gettext("Nothing yet")
end
