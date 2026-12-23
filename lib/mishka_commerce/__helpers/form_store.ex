# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.FormStore do
  @moduledoc """
  The store a form works on, for a form over settings, which has no row and so no `site_id` of its own.

    * a store's admin saves for their own store, and is refused any other;
    * a master who looks at one store (`MishkaCmsCore.Accounts.AdminSite`) saves for that one;
    * a master on All stores names one, or saves for the install (`nil`) where a form allows it.
  """

  alias Ash.Changeset

  @doc """
  The store `actor` saves for under `tenant`, or `:error` when they may not act there.

      FormStore.of(nil, %{site_id: "a"})   #=> {:ok, "a"}
      FormStore.of("a", %{site_id: "a"})   #=> {:ok, "a"}
      FormStore.of("b", %{site_id: nil})   #=> {:ok, "b"}
      FormStore.of("b", %{site_id: "a"})   #=> :error
  """
  @spec of(String.t() | nil, map()) :: {:ok, String.t() | nil} | :error
  def of(nil, %{site_id: site_id}), do: {:ok, site_id}
  def of(site_id, %{site_id: site_id}), do: {:ok, site_id}
  def of(tenant, %{site_id: nil}) when is_binary(tenant), do: {:ok, tenant}
  def of(_tenant, _actor), do: :error

  @doc """
  `query` of a resource without a table, with the rows `read` gives for the store `actor` acts in. It has none when they may
  not act there, or picked no store.

      prepare fn query, %{actor: actor} -> FormStore.fill(query, actor, &rows/2) end

  `read` is given the query and the options of a read: the store as `:tenant`, and the `:actor`.
  """
  @spec fill(Ash.Query.t(), map() | nil, (Ash.Query.t(), keyword() -> [struct()])) ::
          Ash.Query.t()
  def fill(query, actor, read) do
    rows =
      case actor && of(query.tenant, actor) do
        {:ok, site_id} when is_binary(site_id) -> read.(query, tenant: site_id, actor: actor)
        _no_store -> []
      end

    Ash.DataLayer.Simple.set_data(query, rows)
  end

  @doc """
  The currency the amounts of a form are typed in: the `currency` the page handed in the form's `defaults`,
  else the one of the record it changes, else the one of the store it is made for. `nil` while a master on
  All stores has picked none.

  A page that knows its store's currency hands it, so the form does not read the store on each change.
  """
  @spec currency(map()) :: String.t() | nil
  def currency(%{defaults: %{currency: currency}}) when is_binary(currency), do: currency
  def currency(%{form: %{data: %{currency: currency}}}) when is_binary(currency), do: currency
  def currency(state), do: state |> store() |> store_currency()

  @doc "The store picked in the form's store field, or the one the page handed, or the reader's own."
  @spec store(map()) :: String.t() | nil
  def store(%{field_values: %{site_id: site_id}}) when is_binary(site_id) and site_id != "",
    do: site_id

  def store(%{defaults: %{site_id: site_id}}) when is_binary(site_id), do: site_id
  def store(%{current_user: %{site_id: site_id}}), do: site_id
  def store(_state), do: nil

  @doc "The value a field of the form has now, as its action read it."
  @spec value(map(), atom()) :: term()
  def value(%{form: %{source: %AshPhoenix.Form{source: %Changeset{} = changeset}}}, field) do
    case Changeset.fetch_argument(changeset, field) do
      {:ok, value} -> value
      :error -> Changeset.get_attribute(changeset, field)
    end
  end

  def value(_state, _field), do: nil

  defp store_currency(nil), do: nil

  defp store_currency(site_id) do
    case MishkaCommerce.public_store_profile(tenant: site_id, not_found_error?: false) do
      {:ok, %{currency: currency}} -> currency
      _no_store -> nil
    end
  end
end
