# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Validations.Empty do
  @moduledoc """
  A place goes when nothing is in it and nothing is on its way to it, and the Shop never does.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Stock.{Batch, StockLevel}

  @impl true
  def validate(%{data: %{main: true}}, _opts, _context),
    do: refuse(dgettext_noop("errors", "The Shop stays: an order takes from it first."))

  def validate(%{data: %{id: id, site_id: site_id, name: name}}, _opts, _context) do
    opts = [tenant: site_id, authorize?: false]
    units = StockLevel |> Ash.Query.filter(location_id == ^id) |> Ash.sum!(:on_shelf, opts)

    cond do
      (units || 0) > 0 ->
        refuse(dgettext_noop("errors", "Move the {$units} units out of {$name} first."),
          units: units,
          name: name
        )

      Batch
      |> Ash.Query.filter(location_id == ^id and state == :expected)
      |> Ash.exists?(opts) ->
        refuse(dgettext_noop("errors", "A batch is on its way to {$name}."), name: name)

      true ->
        :ok
    end
  end

  defp refuse(message, vars \\ []),
    do: {:error, InvalidChanges.exception(fields: [:active], message: message, vars: vars)}
end
