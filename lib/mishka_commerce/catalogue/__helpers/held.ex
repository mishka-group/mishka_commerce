# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Held do
  @moduledoc """
  Takes the row of a collection before an action changes what is in it, so two people at once come one after the other:

      Changeset.before_action(changeset, &Held.of(&1, :hand))

  The action then works on the row as it is now, not as the page read it. One that was deleted meanwhile, or is of the
  other kind, is refused.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.Collection
  alias MishkaCommerce.Resources.Helpers.EventLock

  @doc "The changeset over the locked row, or refused. `kind` is `:hand`, `:rule` or nil for either."
  @spec of(Changeset.t(), :hand | :rule | nil) :: Changeset.t()
  def of(%{data: %{id: id, site_id: site_id}} = changeset, kind) do
    :ok = EventLock.wait(Collection, site_id)

    case MishkaCommerce.system_lock_collection(id, tenant: site_id, authorize?: false) do
      {:ok, %{removed_at: nil} = now} -> of_kind(%{changeset | data: now}, now, kind)
      _gone -> Changeset.add_error(changeset, field: :id, message: gone())
    end
  end

  defp of_kind(changeset, _now, nil), do: changeset
  defp of_kind(changeset, %{kind: kind}, kind), do: changeset

  defp of_kind(changeset, _now, :hand) do
    message = dgettext_noop("errors", "fills itself: change its rules to change what is in it")
    Changeset.add_error(changeset, field: :kind, message: message)
  end

  defp of_kind(changeset, _now, :rule) do
    message = dgettext_noop("errors", "is kept by hand and has no rules")
    Changeset.add_error(changeset, field: :kind, message: message)
  end

  defp gone, do: dgettext_noop("errors", "is deleted")
end
