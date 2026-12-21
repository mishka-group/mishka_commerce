# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.TimeZone do
  @moduledoc "Holds `attribute` to a name of the IANA time zones, such as `\"Europe/Berlin\"`."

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

    case DateTime.now(Changeset.get_attribute(changeset, attribute) || "") do
      {:ok, _now} ->
        :ok

      {:error, _unknown} ->
        {:error, field: attribute, message: dgettext_noop("errors", "is not a time zone")}
    end
  end
end
