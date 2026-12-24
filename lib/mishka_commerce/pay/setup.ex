# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Setup do
  @moduledoc """
  How far a store is with one payment provider, in words a seller can act on: its `state/1`, what is still
  `missing/1`, and whether it answers (`check/3`), which asks the provider.

  None of it says a key, or what a provider or a program wrote about one.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Pay.{Connection, Keys, Tenant}
  alias MishkaPay.{Check, Provider}

  @typedoc "A word of the kind `:provider` of `MishkaCommerceWeb.Design`."
  @type state :: :connected | :test | :broken | :not_connected

  @typedoc "One thing the check looked at."
  @type checked :: %{name: atom(), ok?: boolean(), label: String.t(), help: String.t() | nil}

  @doc "Where the store stands with a provider."
  @spec state(Connection.t() | nil) :: state()
  def state(nil), do: :not_connected
  def state(%{state: :off}), do: :broken
  def state(%{mode: :test}), do: :test
  def state(_connected), do: :connected

  @doc "Which keys of a set are saved: `%{name:, label:, kept:}` each, `kept` being true, false or `:unreadable`."
  @spec keys(Connection.t(), Tenant.key_set()) :: [map()]
  def keys(%{provider: provider} = connection, key_set) do
    struct = Keys.struct_of(provider)
    words = Keys.words(provider)
    secret = Secret.names(struct)
    attribute = Keys.attribute(key_set)
    held = Map.fetch!(connection, attribute)

    for %{kind: :field, name: name} <- struct.__fields__() do
      text = to_string(name)
      value = held[text]

      %{
        name: name,
        label: get_in(words, [name, :label]) || text,
        kept:
          if(text in secret,
            do: Secret.kept(value, Secret.place(connection, attribute, text)),
            else: value not in [nil, ""]
          )
      }
    end
  end

  @doc "What the seller still has to do before the provider can be relied on, a sentence each."
  @spec missing(Connection.t() | nil) :: [String.t()]
  def missing(%{state: :on, mode: mode, provider: provider} = connection) do
    if Keys.needed?(provider) do
      kept = connection |> keys(mode) |> Map.new(&{&1.name, &1.kept})
      unreadable(kept) ++ no_secret(kept, provider)
    else
      []
    end
  end

  def missing(_not_on), do: []

  defp unreadable(%{secret_key: false}),
    do: [gettext("No keys are saved, so nobody can pay. Paste the keys of your provider.")]

  defp unreadable(kept) do
    if Enum.any?(kept, &match?({_name, :unreadable}, &1)),
      do: [
        gettext("The saved keys can no longer be read, so nobody can pay. Paste them once more.")
      ],
      else: []
  end

  defp no_secret(%{secret_key: false}, _provider), do: []

  defp no_secret(%{webhook_secret: false}, provider) do
    case Provider.capable(provider, :webhook) do
      {:ok, _provider} ->
        [
          gettext(
            "{$provider} cannot tell the store about a payment yet, so orders are marked paid late. Add the address below at {$provider}, then paste the webhook secret it gives you.",
            provider: Provider.label_of(provider)
          )
        ]

      {:error, _no_messages} ->
        []
    end
  end

  defp no_secret(_kept, _provider), do: []

  @doc """
  Asks the provider whether the keys of the set the checkout uses work and whether it knows the store's `address`.
  It calls the provider, so a page runs it away from itself.
  """
  @spec check(String.t(), Connection.t(), String.t()) :: [checked()]
  def check(site_id, %{provider: provider, mode: mode}, address) do
    results =
      Check.run(provider: provider, tenant: Tenant.name(site_id, mode), webhook_url: address)

    for {name, result} <- results, do: said(name, result == :ok, Provider.label_of(provider))
  end

  defp said(name, ok?, provider) do
    {label, help} = words(name, provider)
    %{name: name, ok?: ok?, label: label, help: if(!ok?, do: help)}
  end

  defp words(:provider, _provider),
    do:
      {gettext("The provider is installed"),
       gettext("Ask whoever keeps this site to install it.")}

  defp words(:keys, _provider),
    do: {gettext("The keys are saved"), gettext("Paste the keys of this mode.")}

  defp words(:keys_accepted, provider),
    do:
      {gettext("{$provider} accepts the keys", provider: provider),
       gettext(
         "{$provider} did not accept them. Copy the keys there again, and look that they are of the right account and mode.",
         provider: provider
       )}

  defp words(:webhook_secret, provider),
    do:
      {gettext("The webhook secret is saved"),
       gettext("{$provider} gives it when you add the store's address there.", provider: provider)}

  defp words(:webhook_endpoint, provider),
    do:
      {gettext("{$provider} knows the address of the store", provider: provider),
       gettext(
         "Add the address below at {$provider}, and tick every event about payments, refunds and disputes.",
         provider: provider
       )}

  defp words(_another, _provider),
    do: {gettext("The store is ready to hear from it"), gettext("Try again in a few minutes.")}
end
