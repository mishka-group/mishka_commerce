# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Checks.OwnRun do
  @moduledoc """
  Lets a person read the runs they asked for themself (`MishkaCommerce.Io.Run`), in their own store or, as a master, in any, and only
  those of a list they may open now. Somebody who lost the permission of the customers has no file of them any more. It is asked of a
  run, and of a row that belongs to one through its `run`.
  """

  use Ash.Policy.FilterCheck

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCommerce.Io.Lists

  @impl true
  def describe(_opts), do: "asked for the run, and may open its list"

  @impl true
  def filter(nil, _context, _opts), do: expr(false)

  def filter(%{id: id, site_id: site_id} = person, %{resource: resource}, _opts) do
    lists = Lists.open_to(person)
    any_store? = AdminSite.master?(person)

    if resource == MishkaCommerce.Io.Run do
      expr(asked_by_id == ^id and list in ^lists and (^any_store? or site_id == ^site_id))
    else
      expr(
        run.asked_by_id == ^id and run.list in ^lists and
          (^any_store? or site_id == ^site_id)
      )
    end
  end
end
