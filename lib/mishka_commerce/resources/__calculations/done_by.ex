# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Calculations.DoneBy do
  @moduledoc """
  Who did a thing, as far as the actor of the read may know: the person in the attribute `of`, or nil.

      calculate :done_by, :term, {DoneBy, of: :actor_id}

  A name is told to everybody who sees the thing. An
  account without a name has only its email, which is told to who may read that account and to nobody else:

  | The account | A reader who may read it | Everybody else |
  |---|---|---|
  | of the row's own store | its email | `:colleague` |
  | a master's, or of another store | its email, to a master | `:platform` |

  Who may read an account is the core's own rule for one: the permission of the users, within the reader's site.
  Nothing is known of an account that is gone, and of a row that names none. The store is the row's own `site_id`, and a
  read with no actor is told no email.

  The accounts are read as the system, in one query for a whole list, and never leave this module.
  `MishkaCommerceWeb.Shared.DoneBy` has the words.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Accounts.{AdminSite, User}
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions

  require Ash.Query

  @users ["admin:dashboard:user", "admin:api:user"]

  @typedoc "A name or an email, somebody of the reader's store, or somebody who is not."
  @type t :: String.t() | :colleague | :platform

  @typedoc "The id of an account, and the store of the row that names it."
  @type named :: {String.t() | nil, String.t()}

  @impl true
  def load(_query, opts, _context), do: [opts[:of], :site_id]

  @impl true
  def calculate(rows, opts, %{actor: reader}) do
    named = Enum.map(rows, &{Map.fetch!(&1, opts[:of]), &1.site_id})
    told = told(named, reader)
    Enum.map(named, &told[&1])
  end

  @doc "Who each of these is to `reader`, nil for a reader who is nobody. Who is not known is left out."
  @spec told([named()], reader :: map() | nil) :: %{named() => t()}
  def told(named, reader) do
    wanted = named |> Enum.filter(fn {id, _site_id} -> is_binary(id) end) |> Enum.uniq()
    accounts = accounts(wanted)
    sees? = AccessPermissions.match?(reader, %{}, permissions: @users)

    for {id, site_id} = one <- wanted, account = accounts[id], into: %{} do
      {one, who(account, site_id, sees? and reader)}
    end
  end

  defp accounts([]), do: %{}

  defp accounts(wanted) do
    ids = wanted |> Enum.map(&elem(&1, 0)) |> Enum.uniq()

    User
    |> Ash.Query.select([:id, :name, :email, :site_id])
    |> Ash.Query.filter(id in ^ids)
    |> Ash.read!(authorize?: false, tenant: nil)
    |> Map.new(&{&1.id, &1})
  end

  defp who(%{name: name} = account, site_id, reader) do
    case String.trim(name || "") do
      "" -> unnamed(account, site_id, reader)
      name -> name
    end
  end

  defp unnamed(%{site_id: home, email: email}, site_id, reader) do
    case {is_binary(home) and home == site_id, reads?(reader, home)} do
      {_whose, true} -> to_string(email)
      {true, false} -> :colleague
      {false, false} -> :platform
    end
  end

  defp reads?(false, _home), do: false
  defp reads?(%{site_id: site_id}, site_id) when is_binary(site_id), do: true
  defp reads?(reader, _home), do: AdminSite.master?(reader)
end
