# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceTest do
  use MishkaCommerce.DataCase, async: true

  alias MishkaCmsCore.Runtime.Handlers.BootHandler
  alias MishkaCommerce.Delivery.Told
  alias MishkaCommerce.Extend.Runs
  alias MishkaCommerce.{PluginRun, Repo}
  alias MishkaCommerce.Storefront.{Kept, Tally}

  test "everything the extension ships is supervised, with the process group plugins run in and what the shop remembers" do
    running =
      for {plugin, _pid, _type, _mods} <- Supervisor.which_children(MishkaCommerce.Supervisor),
          do: plugin

    assert Enum.sort(running) ==
             Enum.sort([
               PluginRun.supervisor(),
               Told,
               Kept,
               Tally,
               Runs | MishkaCommerce.Application.plugins()
             ])
  end

  test "the CMS's Oban gets the queues the extension's jobs run in" do
    config = BootHandler.extension_queues([queues: [commerce: 3]], [:mishka_commerce])

    assert Enum.sort(config[:queues]) == [
             commerce: 3,
             commerce_hooks: 5,
             commerce_io: 2,
             commerce_mail: 5,
             commerce_numbers: 2,
             commerce_pay: 5,
             commerce_told: 5
           ]
  end

  test "every job runs in a queue the extension declares, so the host names none" do
    declared = :mishka_commerce |> Application.get_env(:oban_queues) |> Keyword.keys()

    jobs =
      for resource <- Ash.Domain.Info.resources(MishkaCommerce),
          %{name: name, queue: queue} <-
            AshOban.Info.oban_triggers_and_scheduled_actions(resource),
          do: {{resource, name}, queue}

    assert {{MishkaCommerce.Pay.InboxEvent, :process}, :commerce_pay} in jobs
    assert Enum.reject(jobs, fn {_job, queue} -> queue in declared end) == []
  end

  test "each table is what its resource says" do
    for resource <- Ash.Domain.Info.resources(MishkaCommerce),
        Ash.Resource.Info.data_layer(resource) == AshPostgres.DataLayer do
      table = AshPostgres.DataLayer.Info.table(resource)

      %{rows: rows} =
        Repo.query!("SELECT column_name FROM information_schema.columns WHERE table_name = $1", [
          table
        ])

      said = resource |> Ash.Resource.Info.attributes() |> Enum.map(&to_string(&1.source))

      # A second view of a table (`migrate? false`) says a part of it.
      columns = List.flatten(rows)
      whole? = AshPostgres.DataLayer.Info.migrate?(resource)

      assert said -- columns == [] and (columns -- said == [] or not whole?),
             "#{table} is not what #{inspect(resource)} says: run MIX_ENV=test mix ash.codegen"
    end
  end
end
