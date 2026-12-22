# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Changes.SaveRule do
  @moduledoc """
  Saves the number of a rule (`MishkaCommerce.Store.Rule`) as the store's setting, as the person who presses Save.
  A number out of the setting's limits is refused with a sentence, where the setting itself would quietly take the
  nearest one. One that was changed since the form was opened is an `Ash.Error.Changes.StaleRecord`.
  """

  use Ash.Resource.ManualUpdate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.{InvalidAttribute, StaleRecord}
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Settings

  @impl true
  def update(%{data: rule} = changeset, _opts, %{actor: actor}) when is_map(actor) do
    value = Ash.Changeset.get_attribute(changeset, :value)

    with {:ok, site_id} when is_binary(site_id) <- FormStore.of(changeset.tenant, actor),
         :ok <- within(value, rule),
         :ok <- unchanged(rule, site_id),
         {:ok, saved} <- Settings.put(actor, rule.id, value, site_id) do
      {:ok, %{rule | value: saved}}
    else
      {:error, error} -> {:error, error}
      _no_store_of_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  def update(_changeset, _opts, _context), do: {:error, Ash.Error.Forbidden.exception([])}

  defp within(value, %{min: min, max: max})
       when is_integer(value) and (is_nil(min) or value >= min) and (is_nil(max) or value <= max),
       do: :ok

  defp within(_value, %{min: min, max: max}) when is_integer(min) and is_integer(max) do
    refused(dgettext_noop("errors", "A whole number from {$min} to {$max}."), min: min, max: max)
  end

  defp within(_value, _rule),
    do: refused(dgettext_noop("errors", "A whole number is needed."), [])

  defp refused(message, vars),
    do: {:error, InvalidAttribute.exception(field: :value, message: message, vars: vars)}

  defp unchanged(%{id: key, value: opened, __struct__: resource}, site_id) do
    case Settings.get(key, site_id) do
      ^opened -> :ok
      _changed -> {:error, StaleRecord.exception(resource: resource, filter: nil)}
    end
  end
end
