# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Extend.Validations.OwnRights do
  @moduledoc """
  Refuses a key that could do more than the person who makes it (`MishkaCommerce.Extend.Rights`), and one nobody makes. It says which
  right is too much.
  """

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Extend.Rights

  @impl true
  def validate(%{tenant: site_id} = changeset, _opts, %{actor: maker}) do
    wanted = Changeset.get_attribute(changeset, :rights) || []

    case Enum.filter(wanted -- Rights.held(maker, site_id), &(&1 in Rights.all())) do
      [] ->
        :ok

      more ->
        {:error,
         field: :rights,
         message:
           dgettext("errors", "You cannot give what you do not hold yourself: {$rights}.",
             rights: Enum.map_join(more, ", ", &Rights.label/1)
           )}
    end
  end
end
