# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.Runs do
  @moduledoc """
  When a discount runs, from the days a person picked: its status, and the two moments in the store's time zone
  (`MishkaCommerce.Offers.Days`). It also keeps the store's currency on a new one, and only what its kind needs.

    * with no option it is a save of the form: `start` says now, a later day or a draft, and a changed day moves the moment;
    * `now: true` starts it at this moment and keeps its last day;
    * `back: true` puts the status and the first day of an undone start back.

  An end before the start is refused while the form is still open, once the store is known: a person reads it under the
  field and not after the press.

  Only a draft may have no first day. A percent typed before another kind was picked is not kept, so the row says one
  thing.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Offers.{Days, Kinds}

  @needed dgettext_noop("errors", "is required")
  @values %{
    "percent" => [:percent],
    "amount" => [:amount_minor],
    "buy_x_get_y" => [:buy_count, :get_count, :percent],
    "free_delivery" => []
  }
  @every [:percent, :amount_minor, :buy_count, :get_count]

  @impl true
  def change(changeset, opts, _context) do
    changeset
    |> in_order(opts)
    |> Changeset.before_action(&run(&1, opts), prepend?: false)
  end

  defp in_order(%{tenant: site_id} = changeset, []) when is_binary(site_id),
    do: end_after(changeset, first_day(changeset))

  defp in_order(changeset, _opts), do: changeset

  defp first_day(%{action_type: :create} = changeset) do
    case Changeset.get_argument(changeset, :start) do
      :draft -> nil
      :later -> Changeset.get_attribute(changeset, :starts_on)
      _now -> TimeZones.today(changeset.tenant)
    end
  end

  defp first_day(changeset), do: Changeset.get_attribute(changeset, :starts_on)

  defp end_after(changeset, first) do
    last = Changeset.get_attribute(changeset, :ends_on)

    if is_nil(first) or is_nil(last) or not Date.before?(last, first),
      do: changeset,
      else: before_start(changeset, first)
  end

  defp before_start(changeset, first) do
    error =
      InvalidAttribute.exception(
        field: :ends_on,
        message: dgettext_noop("errors", "The end cannot be before the start (%{day})."),
        vars: [day: Localized.date(first)]
      )

    Changeset.add_error(changeset, error)
  end

  defp run(%{valid?: false} = changeset, _opts), do: changeset

  defp run(changeset, now: true) do
    today = TimeZones.today(changeset.tenant)

    changeset
    |> Changeset.force_change_attributes(%{status: :on, starts_on: today, starts_at: now()})
    |> ends()
    |> not_over()
  end

  defp run(changeset, back: true), do: begins(changeset)

  defp run(%{action_type: :create} = changeset, _opts) do
    profile = MishkaCommerce.public_store_profile!(tenant: changeset.tenant, authorize?: false)

    changeset
    |> Changeset.force_change_attribute(:currency, profile.currency)
    |> only_its_own()
    |> unlimited()
    |> started(Changeset.get_argument(changeset, :start))
    |> ends()
  end

  defp run(changeset, _opts) do
    changeset |> only_its_own() |> unlimited() |> picked_first_day() |> ends()
  end

  defp started(changeset, :draft),
    do: Changeset.force_change_attributes(changeset, %{status: :draft, starts_on: nil})

  defp started(changeset, :later) do
    changeset = Changeset.force_change_attribute(changeset, :status, :on)

    case Changeset.get_attribute(changeset, :starts_on) do
      nil ->
        wrong(changeset, :starts_on, @needed)

      day ->
        case Date.compare(day, TimeZones.today(changeset.tenant)) do
          :gt -> begins(changeset)
          _today_or_before -> wrong(changeset, :starts_on, after_today())
        end
    end
  end

  defp started(changeset, _now) do
    today = TimeZones.today(changeset.tenant)

    Changeset.force_change_attributes(changeset, %{
      status: :on,
      starts_on: today,
      starts_at: now()
    })
  end

  defp after_today,
    do: dgettext_noop("errors", "has to be a day after today, or start it now")

  defp picked_first_day(%{data: data} = changeset) do
    case {Changeset.get_attribute(changeset, :starts_on), data.status} do
      {nil, :draft} -> begins(changeset)
      {nil, _runs} -> wrong(changeset, :starts_on, @needed)
      {day, _status} when day == data.starts_on -> changeset
      _moved -> begins(changeset)
    end
  end

  defp begins(changeset) do
    at =
      case Changeset.get_attribute(changeset, :starts_on) do
        nil -> nil
        day -> Days.begins(day, changeset.tenant)
      end

    Changeset.force_change_attribute(changeset, :starts_at, at)
  end

  defp ends(changeset) do
    first = Changeset.get_attribute(changeset, :starts_on)
    last = Changeset.get_attribute(changeset, :ends_on)

    cond do
      is_nil(last) ->
        Changeset.force_change_attribute(changeset, :ends_at, nil)

      not is_nil(first) and Date.before?(last, first) ->
        before_start(changeset, first)

      true ->
        Changeset.force_change_attribute(changeset, :ends_at, Days.over(last, changeset.tenant))
    end
  end

  defp not_over(changeset) do
    case Changeset.get_attribute(changeset, :ends_at) do
      %DateTime{} = at ->
        if DateTime.after?(at, now()), do: changeset, else: wrong(changeset, :ends_on, passed())

      nil ->
        changeset
    end
  end

  defp passed, do: dgettext_noop("errors", "The last day has passed. Pick another one first.")

  defp unlimited(changeset) do
    case Changeset.get_attribute(changeset, :limit_total) do
      0 -> Changeset.force_change_attribute(changeset, :limit_total, nil)
      _some -> changeset
    end
  end

  defp only_its_own(changeset) do
    kind = Changeset.get_attribute(changeset, :kind)
    others = @every -- Map.get(@values, kind, [])
    none = Map.new(others, &{&1, nil})
    none = if kind in Kinds.built_in(), do: Map.put(none, :data, %{}), else: none
    Changeset.force_change_attributes(changeset, none)
  end

  defp wrong(changeset, field, message),
    do: Changeset.add_error(changeset, field: field, message: message)

  defp now, do: DateTime.utc_now()
end
