# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.NoAmounts do
  @moduledoc """
  Refuses to change the currency of a store that holds an amount: a price, a discount, an order. An amount is
  a whole number of its currency's smallest unit (ADR 0004), so 1999 cents would become 1999 yen.

  `any?/1` looks at every resource of the domain that keeps an amount (an attribute named `..._minor`), so a
  new area is asked without a line here. What the store wants to sell in a month is its own, on the profile,
  and is emptied by the change.

  It asks the table with Ecto: a cost no visitor may see is `filterable? false`, and Ash refuses it in every filter, the
  system's own too.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  import Ecto.Query, only: [dynamic: 1, dynamic: 2, from: 2]

  alias Ash.Error.Changes.InvalidAttribute
  alias Ash.Resource.Info
  alias MishkaCommerce.Store.StoreProfile

  @impl true
  def validate(%{data: %{site_id: site_id}}, opts, _context) do
    if any?(site_id, opts[:resources] || resources()) do
      {:error,
       InvalidAttribute.exception(
         field: :currency,
         message:
           dgettext_noop(
             "errors",
             "The store has prices or orders in its currency, so it stays. Another currency needs a store of its own."
           )
       )}
    else
      :ok
    end
  end

  @doc "Whether the store holds an amount in one of `resources`, every one of the domain by default."
  @spec any?(String.t(), [Ash.Resource.t()]) :: boolean()
  def any?(site_id, resources \\ resources()),
    do: Enum.any?(resources, &holds?(&1, amounts(&1), site_id))

  defp resources,
    do: MishkaCommerce |> Ash.Domain.Info.resources() |> Enum.reject(&(&1 == StoreProfile))

  defp amounts(resource) do
    for %{name: name} <- Info.attributes(resource),
        String.ends_with?(to_string(name), "_minor"),
        Ash.DataLayer.data_layer(resource) == AshPostgres.DataLayer,
        do: name
  end

  defp holds?(_resource, [], _site_id), do: false

  defp holds?(resource, names, site_id) do
    amount =
      Enum.reduce(names, dynamic(false), &dynamic([row], ^&2 or not is_nil(field(row, ^&1))))

    query = from(row in resource, where: row.site_id == ^site_id, where: ^amount)
    AshPostgres.DataLayer.Info.repo(resource, :read).exists?(query)
  end
end
