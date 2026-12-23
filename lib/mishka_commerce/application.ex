# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Application do
  @moduledoc """
  Mishka Commerce's OTP application. It supervises the process group plugins run in
  (`MishkaCommerce.PluginRun`), what the shop keeps in memory (`MishkaCommerce.Delivery.Told`,
  `MishkaCommerce.Storefront.Kept` and `MishkaCommerce.Storefront.Tally`) and the mishka_installer hooks the extension ships, each of which
  registers on its event when it starts. Before them it tells Ash of the type of money (`know_money/0`).
  """

  use Application

  alias MishkaCommerce.{Areas, PluginRun}
  alias MishkaCommerce.Delivery.Told
  alias MishkaCommerce.Extend.Runs
  alias MishkaCommerce.Storefront.{Kept, Tally}

  # The hooks on the CMS's own events that belong to no one area. An area ships its own.
  @shared [
    MishkaCommerce.Hooks.Settings,
    MishkaCommerce.Hooks.Install,
    MishkaCommerce.Hooks.Seed,
    MishkaCommerce.Hooks.Notices,
    MishkaCommerce.Hooks.Doctor,
    MishkaCommerce.Hooks.SidebarStatus,
    MishkaCommerceWeb.SidebarMenu
  ]

  @doc """
  Every mishka_installer plugin this extension ships, all of which `start/2` supervises: the shared
  hooks above and what each area adds (`MishkaCommerce.Areas.plugins/0`). A plugin left out never
  registers, so the event it listens on never reaches it.
  """
  @spec plugins() :: [module()]
  def plugins, do: @shared ++ Areas.plugins()

  @doc """
  Adds ash_money's type to the types Ash knows, beside what the CMS names. Without it `+` and `*` of two amounts worked
  out in memory are `nil`, with no error. Ash reads the list each time, so nothing is compiled again.
  """
  @spec know_money() :: :ok
  def know_money do
    known = Application.get_env(:ash, :known_types, [])
    Application.put_env(:ash, :known_types, Enum.uniq(known ++ [AshMoney.Types.Money]))
  end

  @impl true
  def start(_type, _args) do
    :ok = know_money()

    children = [
      {Task.Supervisor, name: PluginRun.supervisor()},
      Told,
      Kept,
      Tally,
      Runs | plugins()
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: MishkaCommerce.Supervisor)
  end
end
