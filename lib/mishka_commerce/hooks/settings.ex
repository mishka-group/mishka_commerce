# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Settings do
  @moduledoc """
  Registers Commerce's settings with the core (`"settings:register"`): every area's own, and who may
  write a key under `commerce.` (`MishkaCommerce.Settings.definitions/0`).
  """

  use MishkaInstaller.Event.Hook, event: "settings:register", initial: %{priority: 40}

  alias MishkaCommerce.Settings

  @impl true
  def call(%{definitions: definitions} = data),
    do: {:reply, %{data | definitions: definitions ++ Settings.definitions()}}
end
