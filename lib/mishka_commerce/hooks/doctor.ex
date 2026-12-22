# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Doctor do
  @moduledoc """
  Commerce's checks in the CMS's "check and repair" window (`"doctor:checks"`,
  `MishkaCmsCore.Install.DoctorChecks`): that the site has its store profile, which every amount and
  every order number is read from, and that the numbers of its stock add up
  (`MishkaCommerce.Stock.Check`). The repair of the first makes it again (`MishkaCommerce.Provision`), that
  of the second believes the shelf and writes a line for the difference.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "doctor:checks", initial: %{priority: 60}

  alias MishkaCommerce.Provision
  alias MishkaCommerce.Stock.Check
  alias MishkaCommerce.Store.StoreProfile

  @impl true
  def call(%{app: :mishka_commerce, checks: checks} = data),
    do: {:reply, %{data | checks: checks ++ [profile(), stock()]}}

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

  defp stock do
    %{
      id: "stock_adds_up",
      label: gettext("The numbers of the stock"),
      permission: "admin:dashboard:commerce:stock",
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &add_up/2,
      repair: %{label: gettext("Set them right"), run: &mend/3}
    }
  end

  defp add_up(site_id, _actor) do
    case Check.drift(site_id) do
      [] -> :ok
      drifts -> {:problems, Enum.map(drifts, &off/1)}
    end
  end

  defp off(%{level: level}) do
    %{
      id: level.id,
      text: gettext("The stock of {$sku} is not what its log comes to.", sku: level.variant.sku),
      repair: gettext("Set it right")
    }
  end

  defp mend(site_id, actor, _problem) do
    case Check.mend(site_id, actor) do
      {:ok, _count} -> {:ok, gettext("The numbers add up again. The log has a line for each.")}
      {:error, _reason} -> {:error, gettext("The numbers could not be set right. Try again.")}
    end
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
