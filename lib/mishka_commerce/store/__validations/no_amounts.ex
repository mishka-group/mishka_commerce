# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.NoAmounts do
  @moduledoc """
  Refuses to change the currency of a store that holds an amount: a price, a discount, an order. Each amount has its
  currency beside it, and a store has one.

  `any?/1` looks at every resource of the domain that keeps an amount, known by its type (`columns/0`), so a new area is
  asked without a line here. A domain with no amount at all raises: that is a mistake in the looking, and an empty answer
  would let the currency change under the prices. What the store wants to sell in a month is its own, on the profile, and is
  emptied by the change.

  It asks the table with Ecto: a cost no visitor may see is `filterable? false`, and Ash refuses it in every filter, the
  system's own too.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  import Ecto.Query, only: [dynamic: 1, dynamic: 2, from: 2]

  alias Ash.Error.Changes.InvalidAttribute
  alias Ash.Resource.Info
  alias MishkaCommerce.Amount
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
  def any?(site_id, resources \\ resources()) do
    resources
    |> columns()
    |> Enum.any?(fn {resource, names} -> holds?(resource, names, site_id) end)
  end

  defp resources,
    do: MishkaCommerce |> Ash.Domain.Info.resources() |> Enum.reject(&(&1 == StoreProfile))

  @doc "The columns that keep an amount in `resources`, every one of the domain by default. Raises when there is none."
  @spec columns([Ash.Resource.t()]) :: [{Ash.Resource.t(), [atom(), ...]}]
  def columns(resources \\ resources()) do
    kept =
      for resource <- resources,
          Ash.DataLayer.data_layer(resource) == AshPostgres.DataLayer,
          [_one | _more] = names <- [amounts(resource)],
          do: {resource, names}

    if kept == [], do: raise(ArgumentError, "no resource keeps an amount: #{inspect(resources)}")
    kept
  end

  defp amounts(resource),
    do: for(%{name: name} = field <- Info.attributes(resource), amount?(field), do: name)

  defp amount?(%{type: Amount}), do: true
  defp amount?(%{type: {:array, Amount}}), do: true

  defp amount?(%{type: Ash.Type.Integer, name: name}),
    do: name |> to_string() |> String.ends_with?("_minor")

  defp amount?(_other), do: false

  defp holds?(resource, names, site_id) do
    amount =
      Enum.reduce(names, dynamic(false), &dynamic([row], ^&2 or not is_nil(field(row, ^&1))))

    query = from(row in resource, where: row.site_id == ^site_id, where: ^amount)
    AshPostgres.DataLayer.Info.repo(resource, :read).exists?(query)
  end
end
