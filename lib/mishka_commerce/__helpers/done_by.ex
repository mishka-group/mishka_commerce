# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.DoneBy do
  @moduledoc """
  Who the person in the attribute `of` is to the actor of the read (`MishkaCommerce.Helpers.Person`), or nil:

      calculate :done_by, :term, {DoneBy, of: :actor_id}

  The store is the row's own `site_id`. A read with no actor is told no email.
  """

  use Ash.Resource.Calculation

  alias MishkaCommerce.Helpers.Person

  @impl true
  def load(_query, opts, _context), do: [opts[:of], :site_id]

  @impl true
  def calculate(rows, opts, %{actor: reader}) do
    named = Enum.map(rows, &{Map.get(&1, opts[:of]), &1.site_id})
    told = Person.told(named, reader)
    Enum.map(named, &told[&1])
  end
end
