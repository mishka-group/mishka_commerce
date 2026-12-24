# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Page.Source do
  @moduledoc """
  Reads what a page behind a link of an email shows, once, on `runtime:page:source` (`MishkaCommerce.Mail.LinkSource`). Every other
  page is handed back before anything is read.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:source", initial: %{priority: 61}

  alias MishkaCommerce.Mail.LinkSource

  @impl true
  def call(given) do
    case LinkSource.read(given) do
      nil -> {:reply, given}
      source -> {:reply, :halt, %{given | source: source}}
    end
  end
end
