# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.TimeZone do
  @moduledoc """
  Holds `attribute` to a name of the IANA time zones, such as `"Europe/Berlin"`. An empty one is left to the
  attribute itself, which says it is required.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @impl true
  def init(opts) do
    case opts[:attribute] do
      attribute when is_atom(attribute) and not is_nil(attribute) -> {:ok, opts}
      _none -> {:error, "TimeZone needs the :attribute it holds"}
    end
  end

  @impl true
  def validate(changeset, opts, _context) do
    attribute = opts[:attribute]
    changeset |> Changeset.get_attribute(attribute) |> known(attribute)
  end

  defp known(nil, _attribute), do: :ok

  defp known(zone, attribute) do
    case DateTime.now(zone) do
      {:ok, _now} ->
        :ok

      {:error, _unknown} ->
        {:error, field: attribute, message: dgettext_noop("errors", "is not a time zone")}
    end
  end
end
