# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Application do
  @moduledoc """
  Mishka Commerce's OTP application. It supervises the mishka_installer hooks the extension ships,
  each of which registers on its event when it starts.
  """

  use Application

  @plugins []

  @doc """
  Every mishka_installer plugin this extension ships, all of which `start/2` supervises. A plugin
  left out of it never registers, so the event it listens on never reaches it.
  """
  @spec plugins() :: [module()]
  def plugins, do: @plugins

  @impl true
  def start(_type, _args),
    do: Supervisor.start_link(plugins(), strategy: :one_for_one, name: MishkaCommerce.Supervisor)
end
