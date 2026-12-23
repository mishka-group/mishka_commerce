# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.Shown do
  @moduledoc """
  Where the site shows a collection: put in the menu or on the home page it is not hidden any more, unless the same write
  says whether it is, and one that comes into the menu stands last in it.
  """

  use Ash.Resource.Change

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Catalogue.Collection

  @impl true
  def change(changeset, _opts, _context), do: changeset |> on_the_site() |> last_in_menu()

  defp on_the_site(%{action_type: :update} = changeset) do
    if Enum.any?([:in_menu, :on_home], &(said(changeset, &1) == true)) and
         said(changeset, :hidden) == nil,
       do: Changeset.force_change_attribute(changeset, :hidden, false),
       else: changeset
  end

  defp on_the_site(changeset), do: changeset

  defp last_in_menu(changeset) do
    if turned_on?(changeset, :in_menu),
      do: Changeset.before_action(changeset, &placed/1),
      else: changeset
  end

  defp said(%{params: params}, field), do: Map.get(params, field, params[to_string(field)])

  defp turned_on?(changeset, field), do: Changeset.fetch_change(changeset, field) == {:ok, true}

  defp placed(changeset) do
    site_id = changeset.tenant || Changeset.get_attribute(changeset, :site_id)

    last =
      Collection
      |> Ash.Query.filter(in_menu and is_nil(removed_at))
      |> Ash.max!(:menu_position, tenant: site_id, authorize?: false)

    Changeset.force_change_attribute(changeset, :menu_position, (last || 0) + 1)
  end
end
