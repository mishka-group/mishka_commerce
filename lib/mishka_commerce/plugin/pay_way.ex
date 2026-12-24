# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.PayWay do
  @moduledoc """
  A way to pay a provider brings: a card, PayPal, cash on delivery. It gives the words, the icon and what the
  checkout asks the provider for, and never holds a provider's code: that is a `MishkaPay.Provider` of
  mishka_pay.

      defmodule MyShop.Pay.Wallet do
        use MishkaCommerce.Plugin.PayWay,
          key: "my_shop.wallet",
          label: "Phone wallet",
          summary: "Paid with the wallet of the phone.",
          provider: "my_bank",
          method: "wallet"
      end

  It shows on the page of its provider and, once the store connected that provider, at the checkout.
  A provider nobody described has one way, its own page, by the provider's name.

  `MishkaCommerce.Test.PayWayCase` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Failure, Plugin, Plugins}

  guardedstruct using: {__MODULE__, :joins} do
    field :provider, String.t(),
      enforce: true,
      derives: "validate(string, not_empty, max_len=60)",
      doc: "The id of the provider at mishka_pay."

    field :method, String.t(),
      derives: "validate(string, not_empty, max_len=60)",
      doc:
        "The provider's own name of the way. Without it the provider's page offers what it has."

    field :icon, String.t(),
      default: "card",
      doc: "The icon beside its name. The first way of a provider gives the provider its own."

    field :tone, atom(),
      default: :info,
      derives: "validate(enum=Atom[ok::warn::bad::info::mute::blue])",
      doc: "The colour behind the icon."

    field :image, String.t(),
      derives: "validate(string, not_empty, max_len=2000)",
      doc:
        "The address of a picture, such as the provider's mark. It is drawn instead of the icon."

    field :by_hand, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether a person of the store marks it paid: the order waits for the money."

    field :buyer_text, String.t(),
      translate: true,
      derives: "validate(string, max_len=400)",
      doc: "What the buyer is told, until the store writes its own."

    field :held_label, String.t(),
      translate: true,
      derives: "validate(string, max_len=80)",
      doc:
        "What the seller reads when they hold the money of an order they make. The label, when not given."

    field :keys, module(),
      doc:
        "The guarded_struct of the provider's keys, when it asks for more than `MishkaCommerce.Pay.Keys` has."

    callback :fits?, [sale :: map(), site_id :: String.t()], boolean(),
      doc:
        "Whether it can pay this sale, `%{total: Money, delivery: map | nil}`: a limit for cash, a country. Always, when not given.",
      optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.list(Events.provider_methods())

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)

  @doc "The ways of `provider` the store has on, in their order."
  @spec of(String.t(), String.t() | nil) :: [struct()]
  def of(provider, site_id) do
    for way <- Plugins.infos(__MODULE__, site_id), way.provider == provider, do: way
  end

  @doc """
  Finds the plugin of the way `method` of `provider` for the store: `{:ok, plugin}`; `:off` when it is installed and
  this store turned it off, which is not offered; `:unknown` when nobody described the way.
  """
  @spec find(String.t(), String.t() | nil, String.t() | nil) :: {:ok, module()} | :off | :unknown
  def find(provider, method, site_id) do
    case Enum.find(Plugins.installed(__MODULE__), &way?(&1, provider, method)) do
      nil -> :unknown
      plugin -> if Plugins.on?(plugin, site_id), do: {:ok, plugin}, else: :off
    end
  end

  @doc "Whether an installed plugin describes a way of `provider`, whatever a store's switch says."
  @spec described?(String.t()) :: boolean()
  def described?(provider) do
    Enum.any?(Plugins.installed(__MODULE__), &(&1.__contract_values__().provider == provider))
  end

  @doc "How `provider` is drawn: as its first way is, or as a card when nobody described it."
  @spec look(String.t()) :: %{icon: String.t(), tone: atom(), image: String.t() | nil}
  def look(provider) do
    __MODULE__
    |> Plugins.installed()
    |> Enum.map(& &1.__contract_values__())
    |> Enum.find(%{icon: "card", tone: :info, image: nil}, &(&1.provider == provider))
    |> Map.take([:icon, :tone, :image])
  end

  @doc """
  Whether the way `method` of `provider` can pay `sale` in the store. One its store turned off cannot. A plugin
  that fails is written down and its way is not offered: a way nobody can vouch for takes no money.
  """
  @spec fits?(String.t(), String.t() | nil, map(), String.t()) :: boolean()
  def fits?(provider, method, sale, site_id) do
    case find(provider, method, site_id) do
      {:ok, plugin} -> not function_exported?(plugin, :fits?, 2) or asked(plugin, sale, site_id)
      :off -> false
      :unknown -> method == nil and not described?(provider)
    end
  end

  defp way?(plugin, provider, method),
    do: match?(%{provider: ^provider, method: ^method}, plugin.__contract_values__())

  defp asked(plugin, sale, site_id) do
    plugin.fits?(sale, site_id) == true
  catch
    kind, reason ->
      Failure.log("The way to pay #{inspect(plugin)}", kind, reason, __STACKTRACE__)
      false
  end

  @doc "Asks the plugins for the struct of the keys of `provider`. The first one that brings one answers."
  @spec keys_struct(String.t() | nil) :: module() | nil
  def keys_struct(provider) do
    Enum.find_value(Plugins.installed(__MODULE__), fn plugin ->
      way = plugin.__contract_values__()
      if way.provider == provider, do: way.keys
    end)
  end
end
