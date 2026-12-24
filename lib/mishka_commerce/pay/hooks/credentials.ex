# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Hooks.Credentials do
  @moduledoc """
  Hands mishka_pay the keys of a store of Commerce, and of nobody else: the one place that opens them.

  It is asked for a provider and a tenant, a name that may come from the address of a webhook, so from anybody.
  It answers only when the name is written exactly as ours (`MishkaCommerce.Pay.Tenant`) and that store has that
  set of keys, saved and readable. For anything else it answers nil and the next plugin is asked, so another
  package's keys on this node are never shadowed.

    * What it answers names the store itself (`tenant:`), not the text it was asked with, and only the webhook
      secret of that store's set. So a message signed for one store is never taken for another's, and one signed
      with test keys never for a live sale.
    * It never falls back: not to the other set, not to another store, not to a key of the install.
    * A provider the store turned off still gets its keys, for the messages and the refunds of what was paid.
      Whether a new payment may start is asked before (`MishkaCommerce.Pay.checkout/2`).
    * A payment settled by hand has no keys. It is only ever live, and kept in
      `MishkaCommerce.Pay.OfflinePayment`.
    * One secret that cannot be opened makes the whole set unusable: a half set would sell and never hear that it was
      paid.
  """

  use MishkaPay.Credentials

  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Pay.{Connection, Keys, Tenant}

  @by_hand :offline_payment in MishkaPay.Ash.Resource.Kinds.kinds()

  @impl MishkaPay.Credentials
  def credentials(provider, tenant) when is_binary(provider) do
    with {:ok, %{site_id: site_id, key_set: key_set}} <- Tenant.parse(tenant),
         {:ok, %Connection{} = connection} <- connection(provider, site_id),
         %{} = keys <- keys(connection, key_set) do
      Map.merge(keys, %{
        tenant: Tenant.name(site_id, key_set),
        mode: key_set,
        refunds: :many
      })
    else
      _not_ours_or_no_keys -> nil
    end
  end

  def credentials(_provider, _tenant), do: nil

  defp connection(provider, site_id) do
    Connection
    |> Ash.Query.for_read(:of_provider, %{provider: provider})
    |> Ash.read_one(tenant: site_id, authorize?: false)
  end

  defp keys(%{provider: provider} = connection, key_set) do
    case {Keys.needed?(provider), key_set} do
      {true, key_set} -> opened(connection, key_set)
      {false, :live} -> by_hand(provider)
      {false, :test} -> nil
    end
  end

  if @by_hand do
    @store MishkaCommerce.Pay.OfflinePayment

    defp by_hand(provider),
      do: if(Keys.by_hand?(provider), do: %{extra: %{store: @store}}, else: %{})
  else
    defp by_hand(_needs_nothing), do: %{}
  end

  defp opened(%{provider: provider} = connection, key_set) do
    attribute = Keys.attribute(key_set)
    secrets = provider |> Keys.struct_of() |> Secret.names()

    values =
      for {name, value} <- Map.fetch!(connection, attribute), is_binary(value) and value != "" do
        if name in secrets,
          do: {name, Secret.open(value, Secret.place(connection, attribute, name))},
          else: {name, {:ok, value}}
      end

    if Enum.all?(values, &usable?(&1, provider, key_set)),
      do: values |> Map.new(fn {name, {:ok, text}} -> {name, String.trim(text)} end) |> pay(),
      else: nil
  end

  defp usable?({name, {:ok, text}}, provider, key_set),
    do: Keys.key_set_of(provider, name, text) in [nil, key_set]

  defp usable?({_name, _unreadable}, _provider, _key_set), do: false

  defp pay(%{"secret_key" => _key} = values), do: Keys.to_pay(values)
  defp pay(_no_secret_key), do: nil
end
