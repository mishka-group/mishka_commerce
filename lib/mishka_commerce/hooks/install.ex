# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Install do
  @moduledoc """
  Puts Commerce in the CMS's installer (`"installer:extension:install"`): `extra` is what the picker
  draws, and the call sets up the site it names (`MishkaCommerce.Provision`). A new site is never made a
  store by itself: an admin asks for it.

  The report is added to `:reports`, as every plugin of the event sees every call.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaInstaller.Event.Hook,
    event: "installer:extension:install",
    initial: %{
      priority: 60,
      extra: [
        %{
          label: gettext_noop("Shop"),
          summary: gettext_noop("Products, orders, payments and delivery: a store on this site"),
          fields: []
        }
      ]
    }

  alias MishkaCommerce.Provision

  @key "mishka_commerce"

  @impl true
  def call(%{key: @key, ask: :install, site_id: site_id, reports: reports} = payload)
      when is_binary(site_id) do
    report =
      case Provision.ensure!(site_id, payload[:answers] || %{}, actor: payload[:actor]) do
        {:ok, report} -> report
        {:error, sentence} -> %{error: sentence}
      end

    {:reply, %{payload | reports: reports ++ [report]}}
  end

  def call(payload), do: {:reply, payload}
end
