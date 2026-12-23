# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.PageSource do
  @moduledoc """
  Reads what a page of the shop shows, once, on `runtime:page:source` (`MishkaCommerce.Storefront.Source`). A page is the shop's by
  the kind of record it shows; every other is handed back before anything is read.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:source", initial: %{priority: 60}

  alias MishkaCommerce.Storefront.Source

  @impl true
  def call(given) do
    case Source.read(given) do
      nil -> {:reply, given}
      source -> {:reply, :halt, %{given | source: source}}
    end
  end
end
