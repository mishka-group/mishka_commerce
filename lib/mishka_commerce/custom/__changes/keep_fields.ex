# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.KeepFields do
  @moduledoc """
  Checks the `custom` of a record against the custom fields its store has (`record:` says of which kind), before it is written.
  What is given goes over what the record held, so a form or an API call names only the fields it changes, and an archived
  field keeps its value.

  A save of `custom` by a person is asked for every field that needs a value, also when it gives what the record has already. A
  write that says nothing of `custom` is not, but a new record always is.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Custom.Fields
  alias MishkaCommerce.Custom.Helpers.Held

  @impl true
  def change(changeset, opts, _context) do
    if given?(changeset) or changeset.action_type == :create,
      do: Changeset.before_action(changeset, &kept(&1, opts[:record])),
      else: changeset
  end

  @impl true
  def atomic(changeset, _opts, _context) do
    if given?(changeset),
      do: {:not_atomic, "each value of custom is checked against the fields of the store"},
      else: :ok
  end

  defp given?(%{params: params} = changeset) do
    is_map_key(params, :custom) or is_map_key(params, "custom") or
      match?({:ok, _custom}, Changeset.fetch_change(changeset, :custom))
  end

  defp kept(%{valid?: false} = changeset, _record), do: changeset

  defp kept(changeset, record) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)
    given = Changeset.get_attribute(changeset, :custom) || %{}
    %{data: %{custom: held}} = changeset = Held.now(changeset)

    case Fields.cast(given, held, Fields.of(record, site_id), site_id, true) do
      {:ok, custom} -> Changeset.force_change_attribute(changeset, :custom, custom)
      {:error, wrong} -> Enum.reduce(wrong, changeset, &refused/2)
    end
  end

  defp refused({key, sentence}, changeset),
    do: Changeset.add_error(changeset, field: :custom, message: sentence, vars: [key: key])
end
