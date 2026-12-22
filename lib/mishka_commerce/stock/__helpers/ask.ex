# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Helpers.Ask do
  @moduledoc "What a visitor's two actions on `MishkaCommerce.Stock.BackInStockRequest` do."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidArgument
  alias MishkaCommerce.Stock.{BackInStockRequest, Shelf}

  @doc "Keeps the address for a live variant that is sold out and says it tells."
  @spec ask(Ash.ActionInput.t(), Ash.Resource.Actions.Implementation.Context.t()) ::
          :ok | {:error, term()}
  def ask(%{arguments: %{consent: false}}, _context),
    do: refuse(:consent, dgettext_noop("errors", "Say yes to one email, so we may write to you."))

  def ask(%{arguments: %{variant_id: variant_id} = asked, tenant: site_id}, _context) do
    case offered?(variant_id, site_id) do
      true ->
        BackInStockRequest
        |> Ash.Changeset.for_create(
          :system_write,
          Map.take(asked, [:variant_id, :email, :language]),
          tenant: site_id,
          authorize?: false
        )
        |> Ash.create!()

        :ok

      false ->
        refuse(:variant_id, dgettext_noop("errors", "is not sold out, or is not for sale"))
    end
  end

  defp offered?(variant_id, site_id) do
    Shelf
    |> Ash.Query.filter(
      id == ^variant_id and active and live and product.sold_out_way == :tell_me and to_sell <= 0
    )
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc "Deletes the request the key belongs to. A key nobody has answers the same."
  @spec stop(Ash.ActionInput.t(), Ash.Resource.Actions.Implementation.Context.t()) :: :ok
  def stop(%{arguments: %{key: key}, tenant: site_id}, _context) do
    BackInStockRequest
    |> Ash.Query.filter(stop_key == ^key)
    |> Ash.bulk_destroy!(:system_forget, %{}, tenant: site_id, authorize?: false)

    :ok
  end

  defp refuse(field, message),
    do: {:error, InvalidArgument.exception(field: field, message: message)}
end
