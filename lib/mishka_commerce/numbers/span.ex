# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Span do
  @moduledoc """
  A stretch of days a page shows, with the one just before it, as long, that it is held against:

      Span.of("month", ~D[2026-12-24])
      #=> %Span{from: ~D[2026-11-25], till: ~D[2026-12-24], was_from: ~D[2026-10-26], was_till: ~D[2026-11-24], by: :day}

  `week` is seven days, `month` thirty, `quarter` thirteen weeks, and `year` twelve months of the calendar with this one.

  A chart of it has a point for each day, week or month (`by`), of which `starts/1` are the first days and `slot/3` says which
  one a day is of. The last point goes on, as `till` is today.
  """

  use GuardedStruct

  @days %{"week" => {7, :day}, "month" => {30, :day}, "quarter" => {91, :week}}
  @names ~w(week month quarter year)
  @usual "month"

  guardedstruct enforce: true do
    field :name, String.t(), derives: "validate(enum=String[week::month::quarter::year])"

    field :from, struct(), derives: "validate(date_struct)"
    field :till, struct(), derives: "validate(date_struct)"
    field :was_from, struct(), derives: "validate(date_struct)"
    field :was_till, struct(), derives: "validate(date_struct)"
    field :by, atom(), derives: "validate(enum=Atom[day::week::month])"
  end

  @doc "The names of the spans, the shortest first."
  @spec names() :: [String.t()]
  def names, do: @names

  @doc "The span of that name that ends `today`, or of 30 days for a name it does not know."
  @spec of(String.t() | nil, Date.t()) :: t()
  def of("year" = name, today) do
    from = today |> Date.beginning_of_month() |> Date.shift(month: -11)

    build(%{
      name: name,
      from: from,
      till: today,
      was_from: Date.shift(from, year: -1),
      was_till: Date.shift(today, year: -1),
      by: :month
    })
  end

  def of(name, today) when is_map_key(@days, name) do
    {days, by} = @days[name]
    from = Date.add(today, 1 - days)

    build(%{
      name: name,
      from: from,
      till: today,
      was_from: Date.add(from, -days),
      was_till: Date.add(from, -1),
      by: by
    })
  end

  def of(_another, today), do: of(@usual, today)

  defp build(attrs) do
    {:ok, span} = builder(attrs)
    span
  end

  @doc "The first day of each point of it."
  @spec starts(t()) :: [Date.t()]
  def starts(%__MODULE__{from: from, till: till, by: by}) do
    from
    |> Stream.iterate(&next(&1, by))
    |> Enum.take_while(&(not Date.after?(&1, till)))
  end

  defp next(day, :day), do: Date.add(day, 1)
  defp next(day, :week), do: Date.add(day, 7)
  defp next(day, :month), do: Date.shift(day, month: 1)

  @doc "Which point, from 0, `day` is of, counted from the first day `from` of the span or of the one before."
  @spec slot(t(), Date.t(), Date.t()) :: integer()
  def slot(%__MODULE__{by: :day}, from, day), do: Date.diff(day, from)
  def slot(%__MODULE__{by: :week}, from, day), do: day |> Date.diff(from) |> Integer.floor_div(7)

  def slot(%__MODULE__{by: :month}, from, day),
    do: (day.year - from.year) * 12 + day.month - from.month
end
