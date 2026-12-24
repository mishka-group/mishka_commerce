# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.SealSecrets do
  @moduledoc """
  Keeps the secrets of a record sealed (`MishkaCommerce.Helpers.Secret`), and keeps the old one when a form
  sends its box back empty. On every action that takes one:

      change {SealSecrets, attribute: :token}
      change {SealSecrets, attribute: :settings, struct: MyPlugin.Settings}
      change {SealSecrets, attribute: :settings, struct: &MyShop.settings_of/1}

  The last one is for a resource whose rows have settings of different kinds: the function is given the
  changeset and answers the struct, or nil for a kind that keeps nothing.

  With `struct` the attribute is a map, and its secrets are the ones the struct says. One that is not in the
  map, or is `""`, stays as it is; one that is `nil` is removed. Without `struct` the attribute is the secret
  itself, and an empty one stays as it is. Removing it is an action of its own, which does not take this
  change: `change set_attribute(:token, nil)`.

  ## What it holds to

    * **The kept secret is the one of the row now**, read under a lock in the transaction of the save, not the
      one the form was opened with. A key changed or removed meanwhile stays changed or removed.
    * **It refuses rather than guesses.** Whatever is still a plain secret after the sealing refuses the save:
      one in a nested map or a list, one under a name the struct does not have, one that is no text. So does
      an upsert action, which cannot know the row it lands on.
    * **A sealed text is taken for one only when it is the row's own.** Code that writes back what it read changes nothing. Any other
      text is a new secret, sealed as it was typed, also one that looks sealed: so nobody brings the secret of another row here.
    * **A secret that cannot be read any more stays as it is.** Nothing here opens it, and the form says that
      it must be typed again.
    * **It is never skipped.** It has no atomic form, so an update needs `require_atomic? false`, and an atomic
      bulk update of the action is refused by Ash.

  The attribute is `sensitive? true`, so `inspect/1` and the event log leave it out.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Resource.Info
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Resources.Helpers.EventLock

  @unsealed dgettext_noop("errors", "could not be sealed, so nothing was saved")

  @impl true
  def init(opts) do
    case opts[:attribute] do
      name when is_atom(name) and not is_nil(name) -> {:ok, opts}
      _none -> {:error, "SealSecrets needs the :attribute it seals"}
    end
  end

  @impl true
  def change(%{context: %{private: %{upsert?: true}}} = changeset, opts, _context),
    do: refused(changeset, opts[:attribute])

  def change(changeset, opts, _context) do
    changeset
    |> untouched(opts)
    |> Changeset.before_action(&sealed(&1, opts))
  end

  # An empty box of a single secret writes nothing at all.
  defp untouched(%{action_type: :update} = changeset, opts) do
    case {opts[:struct], Changeset.fetch_change(changeset, opts[:attribute])} do
      {nil, {:ok, nil}} -> Changeset.clear_change(changeset, opts[:attribute])
      _touched -> changeset
    end
  end

  defp untouched(changeset, _opts), do: changeset

  defp sealed(changeset, opts) do
    attribute = opts[:attribute]

    with {:ok, value} when not is_nil(value) <- Changeset.fetch_change(changeset, attribute),
         {:ok, sealed} <- seal(value, opts[:struct], changeset, attribute) do
      Changeset.force_change_attribute(changeset, attribute, sealed)
    else
      :error -> changeset
      {:ok, nil} -> emptied(changeset, opts)
      :unsealed -> refused(changeset, attribute)
    end
  end

  defp refused(changeset, attribute),
    do: Changeset.add_error(changeset, field: attribute, message: @unsealed)

  # A whole map set to nil still keeps the secrets of the row.
  defp emptied(changeset, opts) do
    case opts[:struct] do
      nil ->
        changeset

      _struct ->
        changeset |> Changeset.force_change_attribute(opts[:attribute], %{}) |> sealed(opts)
    end
  end

  defp seal(value, nil, changeset, attribute) do
    with {:ok, now} <- now(changeset, attribute),
         do: secret(value, now, place(changeset, attribute))
  end

  defp seal(value, choose, changeset, attribute) when is_function(choose, 1),
    do: seal(value, choose.(changeset) || :none, changeset, attribute)

  defp seal(empty, :none, _changeset, _attribute) when empty == %{}, do: {:ok, empty}
  defp seal(_value, :none, _changeset, _attribute), do: :unsealed

  defp seal(%{} = value, struct, changeset, attribute) do
    names = Secret.names(struct)
    fields = Enum.map(struct.__fields__(), &to_string(&1.name))
    {typed, rest} = value |> texts() |> Map.split(names)

    with false <- plain?(Map.take(rest, fields), :fields),
         false <- plain?(Map.drop(rest, fields), :unknown),
         {:ok, now} <- now(changeset, attribute),
         {:ok, secrets} <- secrets(names, typed, texts(now), &place(changeset, attribute, &1)) do
      {:ok, Map.merge(rest, secrets)}
    else
      _refused -> :unsealed
    end
  end

  defp seal(_value, _struct, _changeset, _attribute), do: :unsealed

  defp place(%{resource: resource} = changeset, attribute, name \\ nil) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)
    Secret.place({resource, site_id}, attribute, name)
  end

  defp secrets(names, typed, now, place) do
    Enum.reduce_while(names, {:ok, %{}}, fn name, {:ok, sealed} ->
      case secret(Map.get(typed, name, ""), now[name], place.(name)) do
        {:ok, nil} -> {:cont, {:ok, sealed}}
        {:ok, secret} -> {:cont, {:ok, Map.put(sealed, name, secret)}}
        :unsealed -> {:halt, :unsealed}
      end
    end)
  end

  defp secret(nil, _now, _place), do: {:ok, nil}
  defp secret(same, now, _place) when same in ["", now] and now in [nil, ""], do: {:ok, now}
  defp secret(same, now, place) when same in ["", now], do: {:ok, Secret.renewed(now, place)}
  defp secret(%Secret{} = typed, _now, place), do: {:ok, Secret.seal(Secret.reveal(typed), place)}

  defp secret(typed, _now, place) when is_binary(typed) and typed != "",
    do: {:ok, Secret.seal(typed, place)}

  defp secret(_no_text, _now, _place), do: :unsealed

  defp plain?(%Secret{}, _where), do: true
  defp plain?(%_struct{}, _where), do: false
  defp plain?(values, _where) when is_list(values), do: Enum.any?(values, &plain?(&1, :unknown))

  # The struct answers for its own fields, by name. Under any other name nobody does.
  defp plain?(%{} = map, where) do
    Enum.any?(map, fn {name, value} ->
      plain?(value, :unknown) or
        (where == :unknown and value not in [nil, ""] and Secret.sounds?(name))
    end)
  end

  defp plain?(_value, _where), do: false

  defp now(%{action_type: :update, resource: resource, data: data} = changeset, attribute) do
    tenant = changeset.tenant || Map.get(data, Info.multitenancy_attribute(resource))
    key = Map.take(data, Info.primary_key(resource))
    lock = if Ash.DataLayer.data_layer_can?(resource, {:lock, :for_update}), do: :for_update
    :ok = events_first(lock, resource, tenant)

    with {:ok, row} <- Ash.get(resource, key, tenant: tenant, authorize?: false, lock: lock),
         do: {:ok, Map.get(row, attribute)}
  end

  defp now(_new_row, _attribute), do: {:ok, nil}

  defp events_first(:for_update, resource, "" <> _ = site_id),
    do: EventLock.wait(resource, site_id)

  defp events_first(_no_lock, _resource, _site_id), do: :ok

  defp texts(%{} = map), do: Map.new(map, fn {name, value} -> {to_string(name), value} end)
  defp texts(_none), do: %{}
end
