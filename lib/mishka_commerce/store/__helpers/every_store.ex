# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.EveryStore do
  @moduledoc "Every store of the node, for what each has to have done once, such as facts a release adds to rows from before it."

  alias Ash.Query
  alias MishkaCommerce.Store.StoreProfile

  @every_store %{shared: %{private: %{multitenancy: :bypass_all}}}

  @doc "Runs `work` with the id of each store, one after the other."
  @spec each((String.t() -> term())) :: :ok
  def each(work) when is_function(work, 1) do
    StoreProfile
    |> Query.set_context(@every_store)
    |> Query.select([:site_id])
    |> Query.sort(:site_id)
    |> Ash.read!(authorize?: false)
    |> Enum.each(&work.(&1.site_id))
  end
end
