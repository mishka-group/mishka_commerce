# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.Team do
  @moduledoc """
  How many people of a store hold each ready set of permissions (`MishkaCommerce.Permissions.roles/0`). A person counts
  once, in the first set of `roles/0` they hold whole; `:owner` is who holds all of the shop, and `:others` who holds
  some of it and no whole set.
  """

  alias MishkaCmsCore.Accounts.UserPermission
  alias MishkaCommerce.Permissions

  require Ash.Query

  @shop "admin:dashboard:commerce:"
  @everything ["*", "admin:*", "admin:dashboard:*", "admin:dashboard:commerce:*"]

  @typedoc "Who somebody is in the shop."
  @type role :: :owner | :others | atom()

  @doc "The people of the store in each role, the roles with nobody too. Numbers only."
  @spec counts(String.t()) :: %{role() => non_neg_integer()}
  def counts(site_id) do
    held =
      site_id
      |> names()
      |> Enum.group_by(& &1.user_id, & &1.permission.name)
      |> Enum.frequencies_by(fn {_user_id, names} -> role(names) end)

    [:owner | Keyword.keys(Permissions.roles())]
    |> Map.new(&{&1, 0})
    |> Map.merge(%{others: 0})
    |> Map.merge(held)
  end

  defp names(site_id) do
    UserPermission
    |> Ash.Query.filter(
      user.site_id == ^site_id and
        (permission.name in ^@everything or contains(permission.name, ^@shop))
    )
    |> Ash.Query.load(:permission)
    |> Ash.read!(authorize?: false)
  end

  @doc "The role of somebody who holds `names`."
  @spec role([String.t()]) :: role()
  def role(names) do
    case Enum.any?(names, &(&1 in @everything)) do
      true ->
        :owner

      false ->
        Enum.find_value(Permissions.roles(), :others, fn {role, set} ->
          set -- names == [] && role
        end)
    end
  end
end
