# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Page.Head do
  @moduledoc """
  Takes the head code of the site, its analytics say, off the pages behind the links of an email, on `runtime:page:head`: the key in the
  address is all it takes to open one, and such a script sends the address to somebody else. It runs after every plugin that adds
  something.
  """

  use MishkaInstaller.Event.Hook, event: "runtime:page:head", initial: %{priority: 100}

  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.Mail.LinkPages

  @impl true
  def call(%{site_id: "" <> site_id, path: "" <> path} = head) do
    with {:ok, %{name: site}} <- SiteState.get(site_id),
         {_kind, _key} <- LinkPages.at(path, site) do
      {:reply, :halt, %{head | items: []}}
    else
      _another_page -> {:reply, head}
    end
  end

  def call(head), do: {:reply, head}
end
