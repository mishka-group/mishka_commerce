# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Notices do
  @moduledoc """
  Gives Commerce's notices (`MishkaCommerce.Events.notices/0`) to the installer's list of the events a
  project fires (`MishkaInstaller.Event.Discovery`), which Mishka Automation reads for what a workflow
  can start on. Discovery finds a call of the installer's own hook in compiled code, and
  `MishkaCommerce.PluginRun.tell/3` walks the plugins itself.
  """

  use MishkaInstaller.Event.Hook, event: "mishka_installer:event:discovery"

  alias MishkaCommerce.Events

  @impl true
  def call(events) do
    notices =
      for name <- Events.notices(), do: %{event: name, app: :mishka_commerce, module: Events}

    {:reply, events ++ notices}
  end
end
