# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Doctor do
  @moduledoc """
  Commerce's checks in the CMS's "check and repair" window (`"doctor:checks"`,
  `MishkaCmsCore.Install.DoctorChecks`): that the site has its store profile, which every amount and
  every order number is read from. Its repair makes it again (`MishkaCommerce.Provision`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "doctor:checks", initial: %{priority: 60}

  alias MishkaCommerce.Provision
  alias MishkaCommerce.Store.StoreProfile

  @impl true
  def call(%{app: :mishka_commerce, checks: checks} = data),
    do: {:reply, %{data | checks: checks ++ [profile()]}}

  def call(data), do: {:reply, data}

  defp profile do
    %{
      id: "store_profile",
      label: gettext("The store's details"),
      permission: Provision.required(),
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &check/2,
      repair: %{label: gettext("Make them again"), run: &repair/3}
    }
  end

  # The window asks for the site's own permission, which its holder may have without the shop's, so
  # the check looks for the row itself.
  defp check(site_id, _actor) do
    case Ash.exists?(StoreProfile, tenant: site_id, authorize?: false) do
      true ->
        :ok

      false ->
        {:problems,
         [
           %{
             id: "missing",
             text: gettext("This site has no store details, so it cannot sell."),
             repair: gettext("Make them")
           }
         ]}
    end
  end

  defp repair(site_id, actor, _problem) do
    with {:ok, _report} <- Provision.ensure!(site_id, %{}, actor: actor),
         do: {:ok, gettext("The store has its details again. Check them in Settings.")}
  end
end
