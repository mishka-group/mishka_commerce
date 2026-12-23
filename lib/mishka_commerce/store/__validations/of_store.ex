# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.OfStore do
  @moduledoc """
  The amounts of a row are in the one currency its store charges in:

      validate {OfStore, fields: [:price, :compare_at, :cost]}

  It looks only at what is changed, and reads the store once for all of them.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Store.StoreProfile

  @impl true
  def init(opts) do
    case opts[:fields] do
      [_one | _more] -> {:ok, opts}
      _none -> {:error, "name the amounts in `fields`"}
    end
  end

  @impl true
  def validate(changeset, opts, _context) do
    given =
      for field <- opts[:fields],
          Changeset.changing_attribute?(changeset, field),
          %Money{currency: currency} <- [Changeset.get_attribute(changeset, field)],
          do: {field, to_string(currency)}

    if given == [], do: :ok, else: of_store(given, charged_in(changeset))
  end

  defp of_store(given, charged_in) do
    case Enum.find(given, fn {_field, currency} -> currency != charged_in end) do
      nil ->
        :ok

      {field, _another} ->
        {:error,
         field: field,
         message: dgettext_noop("errors", "is in another currency than the store charges in")}
    end
  end

  defp charged_in(%{resource: StoreProfile} = changeset),
    do: Changeset.get_attribute(changeset, :currency)

  defp charged_in(%{tenant: site_id}) do
    StoreProfile
    |> Ash.Query.filter(site_id == ^site_id)
    |> Ash.Query.select([:currency])
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> then(&(&1 && &1.currency))
  end
end
