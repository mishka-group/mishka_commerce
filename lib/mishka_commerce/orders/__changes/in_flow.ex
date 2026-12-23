# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.InFlow do
  @moduledoc """
  Keeps the steps of a store in order, whoever changes them (`does:` `:add`, `:move`, `:name`,
  `:first_name`, `:remove` or `:restore`). The flow is held while it is
  read, judged and written, so two at once leave one order with no gap and no name twice. All but `:add` and `:name` are about
  the step as it is by then, so a page that shows it as it was does the same.

  The core's steps and a plugin's keep their place. A step of the store's own stands after Paid, to which only the money
  brings an order, and before the last one, which ends it.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Orders.Flow

  @impl true
  def change(changeset, opts, _context),
    do: Changeset.before_action(changeset, &held(&1, opts[:does]))

  defp held(%{valid?: false} = changeset, _does), do: changeset

  defp held(changeset, does) do
    site_id = changeset.tenant || changeset.data.site_id
    Flow.all(site_id)

    Flow.alone(site_id, fn ->
      steps = Flow.read(site_id)
      changeset |> now(steps, does) |> named(steps, does) |> done(steps, does)
    end)
  end

  defp now(changeset, _steps, does) when does in [:add, :name], do: changeset

  defp now(%{data: %{id: id}} = changeset, steps, does) do
    changeset = %{changeset | data: Enum.find(steps, &(&1.id == id))}

    case does do
      :move -> changeset
      :first_name -> first_name(changeset)
      :remove -> Changeset.force_change_attribute(changeset, :removed_at, DateTime.utc_now())
      :restore -> Changeset.force_change_attribute(changeset, :removed_at, nil)
    end
  end

  defp named(changeset, _steps, does) when does in [:move, :remove], do: changeset

  defp named(%{data: %{kind: :store}} = changeset, _steps, :first_name) do
    words =
      dgettext("errors", "This step is the store's own, so it has only the name you gave it.")

    refused(changeset, :name, words)
  end

  defp named(%{data: %{id: id, kind: kind}} = changeset, steps, does) do
    first = if does != :add, do: steps |> Enum.find(&(&1.id == id)) |> Map.fetch!(:first_label)
    name = Changeset.get_attribute(changeset, :name) || first
    changeset = if name == first and kind != :store, do: first_name(changeset), else: changeset

    others = for %{on?: true, id: other} = one <- steps, other != id, do: low(one.label)

    if low(name) in others,
      do: refused(changeset, :name, dgettext("errors", "Another step has this name.")),
      else: has_name(changeset, kind)
  end

  defp has_name(changeset, :store) do
    if Changeset.get_attribute(changeset, :name),
      do: changeset,
      else: refused(changeset, :name, dgettext("errors", "is required"))
  end

  defp has_name(changeset, _core_or_plugin), do: changeset

  defp first_name(changeset), do: Changeset.force_change_attribute(changeset, :name, nil)

  defp low(name), do: name |> to_string() |> String.trim() |> String.downcase()

  defp done(%{valid?: false} = changeset, _steps, _does), do: changeset
  defp done(changeset, _steps, does) when does in [:name, :first_name, :restore], do: changeset

  defp done(%{data: %{kind: :store}} = changeset, _steps, :remove), do: changeset

  defp done(%{data: %{kind: :store, id: id}} = changeset, steps, :move) do
    on = Enum.filter(steps, & &1.on?)
    from = Enum.find_index(on, &(&1.id == id))
    to = min(Changeset.get_argument(changeset, :to), length(on) - 1)

    cond do
      from == to -> changeset
      to <= at(on, "paid") -> refused(changeset, :position, after_paid())
      to >= length(on) - 1 -> refused(changeset, :position, before_last())
      true -> moved(changeset, steps, Enum.at(on, to), from < to)
    end
  end

  defp done(changeset, _steps, does) when does in [:move, :remove],
    do:
      refused(
        changeset,
        :position,
        dgettext("errors", "This step is not the store's own, so it stays where it is.")
      )

  defp done(changeset, steps, :add) do
    key = Changeset.get_argument(changeset, :after)
    named = Enum.find(steps, &(&1.key == key and &1.on?))
    own = Enum.count(steps, &(&1.kind == :store and is_nil(&1.removed_at)))

    cond do
      own >= Flow.most() -> refused(changeset, :name, most())
      named == nil -> refused(changeset, :after, dgettext("errors", "This step is not there."))
      key == "placed" -> refused(changeset, :after, after_paid())
      key == List.last(Flow.core()) -> refused(changeset, :after, before_last())
      true -> added(changeset, steps, key)
    end
  end

  defp added(changeset, steps, key) do
    {before, later} = Enum.split(steps, at(steps, key) + 1)
    :ok = Flow.place(later, length(before) + 1)

    Changeset.force_change_attributes(changeset, %{
      key: "own_" <> String.downcase(Ash.UUIDv7.generate()),
      kind: :store,
      icon: "flag",
      position: length(before)
    })
  end

  defp moved(%{data: %{id: id}} = changeset, steps, %{id: neighbour}, later?) do
    {[step], others} = Enum.split_with(steps, &(&1.id == id))
    at = Enum.find_index(others, &(&1.id == neighbour)) + if(later?, do: 1, else: 0)

    others
    |> List.insert_at(at, step)
    |> Enum.with_index()
    |> Enum.reject(fn {one, _place} -> one.id == id end)
    |> Enum.each(fn {one, place} -> if one.position != place, do: placed(one, place) end)

    Changeset.force_change_attribute(changeset, :position, at)
  end

  defp placed(step, at) do
    Ash.update!(step, %{position: at},
      action: :system_place,
      tenant: step.site_id,
      authorize?: false
    )
  end

  defp at(steps, key), do: Enum.find_index(steps, &(&1.key == key))

  defp after_paid,
    do:
      dgettext(
        "errors",
        "A step of your own comes after Paid: only the money brings an order there."
      )

  defp before_last, do: dgettext("errors", "A step of your own comes before the last one.")

  defp most,
    do:
      dgettext(
        "errors",
        ".input {$count :number}\n.match $count\none {{A store has at most {$count} step of its own.}}\n* {{A store has at most {$count} steps of its own.}}",
        count: Flow.most()
      )

  defp refused(changeset, field, message),
    do: Changeset.add_error(changeset, field: field, message: message)
end
