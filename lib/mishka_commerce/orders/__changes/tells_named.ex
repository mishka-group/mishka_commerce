# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.TellsNamed do
  @moduledoc """
  A note that names a colleague, "@mara", tells them (`MishkaCmsCore.Notify`), once the note is written. A name is their name with no
  spaces, or what stands before the @ of their email, in any letters. Only somebody of the store's team who may read orders can be
  named: another name refuses the note, so nobody waits for an answer of a person who was never told.

  The notification says the number of the order and nothing of the note, which may hold what only the page may show.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Notify
  alias MishkaCommerce.{Failure, Permissions}
  alias MishkaCommerce.Orders.Order

  @name ~r/(?<![\p{L}\p{N}._%+-])@([\p{L}\p{N}][\p{L}\p{N}._-]*)/u
  @noted "commerce:order:noted"
  @page "/admin/dashboard/commerce/orders"

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> Changeset.before_action(&named/1)
    |> Changeset.after_transaction(&told(&1, &2, actor))
  end

  @doc "The names a note calls, as they were typed."
  @spec names(String.t() | nil) :: [String.t()]
  def names(nil), do: []

  def names(words) do
    @name
    |> Regex.scan(words, capture: :all_but_first)
    |> List.flatten()
    |> Enum.map(&String.trim_trailing(&1, "."))
    |> Enum.uniq()
  end

  defp named(%{tenant: site_id} = changeset) do
    case changeset |> Changeset.get_attribute(:words) |> names() do
      [] ->
        changeset

      names ->
        team = team(site_id)
        found = Map.new(names, &{&1, team[key(&1)]})

        case Enum.find(names, &is_nil(found[&1])) do
          nil -> Changeset.put_context(changeset, :order_named, Map.values(found))
          nobody -> Changeset.add_error(changeset, field: :words, message: unknown(nobody))
        end
    end
  end

  defp unknown(name),
    do: dgettext("errors", "Nobody in the team of this store is called @{$name}.", name: name)

  defp team(site_id) do
    names = Permissions.names(:order)

    User
    |> Ash.Query.filter(site_id == ^site_id)
    |> Ash.Query.filter(exists(permissions, true))
    |> Ash.Query.load(:permissions)
    |> Ash.read!(authorize?: false, tenant: site_id)
    |> Enum.filter(&AccessPermissions.match?(&1, %{}, permissions: names))
    |> Enum.flat_map(fn user -> for key <- keys(user), do: {key, user.id} end)
    |> Map.new()
  end

  defp keys(%{name: name, email: email}) do
    [before | _host] = email |> to_string() |> String.split("@")
    [name || "", before] |> Enum.map(&key/1) |> Enum.reject(&(&1 == ""))
  end

  defp key(name), do: name |> String.replace(~r/\s+/u, "") |> String.downcase()

  defp told(%{context: %{order_named: ids}}, {:ok, note} = done, actor) do
    order = Ash.get!(Order, note.order_id, tenant: note.site_id, authorize?: false)

    case Notify.deliver(news(order), users: ids, site_id: note.site_id, actor: actor) do
      {:error, error} -> Failure.log("telling who a note names", :error, error, [])
      _told -> :ok
    end

    done
  end

  defp told(_changeset, done, _actor), do: done

  defp news(order) do
    %{
      type: @noted,
      title: gettext_noop("A colleague named you in a note"),
      body: order.number,
      severity: :info,
      link: "#{@page}/#{order.id}",
      source: "mishka_commerce"
    }
  end
end
