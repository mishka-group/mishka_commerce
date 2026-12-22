# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Stock.Actions.FromForm do
  @moduledoc """
  What a form of the Stock page with no table of its own does (`does: :low_from` or `:move`): the action of the
  shelf, as the person who sent it, on the variant as that person may read it. Its `called` is the variant's
  name for the page's words, and `group_id` what an undo names. What the shelf's action refuses in an argument is said at
  the form's field of that name.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.{InvalidArgument, InvalidAttribute}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Stock.Shelf
  alias MishkaCommerceWeb.Parts.Stock.Words

  @doc "The form's `before_save`: the variant is the one the page handed it, whatever was sent."
  @spec handed(map(), map()) :: map()
  def handed(%{"form" => values} = params, %{defaults: %{variant_id: id}}),
    do: %{params | "form" => Map.put(values, "variant_id", id)}

  def handed(params, _state), do: params

  @impl true
  def create(changeset, opts, %{actor: actor}) do
    asked = changeset.attributes

    with {:ok, shelf} <- shelf(asked.variant_id, actor),
         by = Reader.acting(actor, shelf.site_id),
         {:ok, done} <- run(opts[:does], shelf, asked, by) do
      form = struct(changeset.resource, asked)
      {:ok, answered(%{form | id: Ash.UUID.generate(), called: Words.variant(shelf)}, done)}
    end
  end

  defp shelf(id, %{site_id: site_id} = actor) do
    action = if site_id, do: :list, else: :master_list

    Shelf
    |> Ash.Query.for_read(action, %{}, actor: actor, tenant: site_id)
    |> Ash.Query.filter(id == ^id)
    |> Ash.Query.load([:name])
    |> Ash.read_one()
    |> case do
      {:ok, nil} -> {:error, wrong(:variant_id, dgettext_noop("errors", "is gone"))}
      answer -> answer
    end
  end

  defp run(:low_from, shelf, %{low_from: low_from}, by),
    do: MishkaCommerce.set_low_from(shelf, low_from, by)

  defp run(:move, _shelf, %{from_id: place, to_id: place}, _by),
    do: {:error, wrong(:to_id, dgettext_noop("errors", "is the place the units leave"))}

  defp run(:move, shelf, %{from_id: from_id, to_id: to_id, units: units}, by) do
    case MishkaCommerce.move_stock(shelf, from_id, to_id, units, by) do
      {:error, %{errors: errors}} -> {:error, Enum.map(errors, &on_field/1)}
      answer -> answer
    end
  end

  defp on_field(%InvalidArgument{field: field, message: message, vars: vars}),
    do: InvalidAttribute.exception(field: field, message: message, vars: vars)

  defp on_field(error), do: error

  defp wrong(field, message), do: InvalidAttribute.exception(field: field, message: message)

  defp answered(%{group_id: _none} = form, done),
    do: %{form | group_id: Ash.Resource.get_metadata(done, :group_id)}

  defp answered(form, _done), do: form
end
