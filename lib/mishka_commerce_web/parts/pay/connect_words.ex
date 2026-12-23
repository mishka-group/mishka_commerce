# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.ConnectWords do
  @moduledoc """
  What the forms of a payment provider ask and say (`MishkaCommerce.Pay.Fragments.ConnectionForm`).

  The page hands the form what it knows in `defaults`: `free`, the providers this store may connect, and `host`, the
  store's own address, from which the address for the provider's messages is made.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Helpers
  alias MishkaCommerce.Pay.{Keys, Tenant}
  alias MishkaCommerce.Plugin.PayWay
  alias MishkaCommerceWeb.FieldTypes.StructFields
  alias MishkaCommerceWeb.Parts.Pay.ProviderEntry
  alias MishkaCommerceWeb.WebhookController
  alias MishkaPay.Provider
  alias Phoenix.HTML.Form

  @doc "The providers to pick from, each with the ways to pay it brings."
  @spec providers(map()) :: [map()]
  def providers(%{defaults: %{free: free}, current_user: %{site_id: site_id}}) do
    for id <- free do
      look = PayWay.look(id)

      %{
        value: id,
        label: Provider.label_of(id),
        description: ProviderEntry.ways(id, site_id),
        icon: look.icon,
        image: look.image
      }
    end
  end

  def providers(_nothing_known), do: []

  @doc "The two modes, each with what it does."
  @spec modes(map()) :: [map()]
  def modes(_state) do
    [
      %{
        value: :test,
        label: gettext("Test mode"),
        description: gettext("No real money moves. Try the checkout first.")
      },
      %{
        value: :live,
        label: gettext("Live"),
        description: gettext("Buyers pay with real money.")
      }
    ]
  end

  @doc "Whether every provider is connected already, so there is nothing to pick."
  @spec nothing_left?(map()) :: boolean()
  def nothing_left?(%{mode: :create, defaults: %{free: []}}), do: true
  def nothing_left?(_state), do: false

  @doc "What is said then."
  @spec nothing_left() :: String.t()
  def nothing_left do
    gettext(
      "Every provider that is installed is connected for this store. A new one comes as a plugin of Mishka Pay."
    )
  end

  @doc "Whether the picked provider needs no key at all."
  @spec no_keys?(map()) :: boolean()
  def no_keys?(state) do
    case provider(state) do
      nil -> false
      provider -> not Keys.needed?(provider)
    end
  end

  @doc "What is said then."
  @spec no_keys() :: String.t()
  def no_keys do
    gettext(
      "It needs no account and has no test mode. You mark an order as paid yourself when the money arrives."
    )
  end

  @doc "Whether the form asks for the mode: a provider with keys has two."
  @spec asks_mode?(map()) :: boolean()
  def asks_mode?(state), do: needs_keys?(state)

  @doc "Whether the form asks for the keys of `key_set`: of the picked mode while connecting, of both afterwards."
  @spec asks?(map(), Tenant.key_set()) :: boolean()
  def asks?(%{mode: :update} = state, _key_set), do: needs_keys?(state)
  def asks?(state, key_set), do: needs_keys?(state) and mode(state) == key_set

  defp needs_keys?(state) do
    case provider(state) do
      nil -> false
      provider -> Keys.needed?(provider)
    end
  end

  defp provider(%{form: %{data: %{provider: provider}}}) when is_binary(provider), do: provider

  defp provider(%{form: %Form{} = form}) do
    case Form.input_value(form, :provider) do
      provider when is_binary(provider) and provider != "" -> provider
      _none -> nil
    end
  end

  defp provider(_state), do: nil

  defp mode(%{form: form}),
    do: if(to_string(Form.input_value(form, :mode)) == "live", do: :live, else: :test)

  @doc "The boxes for the keys of `key_set`, in the provider's own words."
  @spec keys(map(), Tenant.key_set()) :: keyword()
  def keys(state, key_set) do
    provider = provider(state)

    StructFields.options(state, attribute(key_set),
      struct: Keys.struct_of(provider),
      words: words(provider, state, key_set)
    )
  end

  defp attribute(:test), do: :test_keys
  defp attribute(:live), do: :live_keys

  defp words(provider, %{defaults: %{host: host}, current_user: %{site_id: site_id}}, key_set)
       when is_binary(provider) and is_binary(host) do
    words = Keys.words(provider)

    case Provider.capable(provider, :webhook) do
      {:ok, _provider} ->
        Map.update!(
          words,
          :webhook_secret,
          &with_address(&1, address(host, provider, site_id, key_set))
        )

      {:error, _no_messages} ->
        words
    end
  end

  defp words(provider, _state, _key_set), do: Keys.words(provider)

  defp with_address(said, address) do
    help =
      gettext("{$help} The address of this store for it: {$address}",
        help: said[:help] || "",
        address: address
      )

    Map.put(said, :help, String.trim(help))
  end

  @doc "The address the provider sends its messages for one set of keys to, on the store's own `host`."
  @spec address(String.t(), String.t(), String.t(), Tenant.key_set()) :: String.t()
  def address(host, provider, site_id, key_set),
    do:
      host
      |> Helpers.site_url("/")
      |> WebhookController.address(provider, Tenant.name(site_id, key_set))
end
