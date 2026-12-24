# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Recovery do
  @moduledoc """
  The rule of a store for its left carts: when a cart counts as left, and which reminder goes when. Everything here is the store's to change.

  | What | Where it is kept |
  |---|---|
  | the minutes without a press after which a cart is left | setting `commerce.carts.left_after` |
  | the hours until the first reminder | setting `commerce.carts.first_after` |
  | whether a reminder goes by itself, its words, its code | the emails `cart1`, `cart2` and `cart3` on the page Emails (`MishkaCommerce.Mail.Templates`) |
  | the one segment the last reminder is for | setting `commerce.carts.last_segment`; without one it never goes |

  The second goes a day after the cart was left, or a day after a first that waits as long; the last after three days, or a day after the second.
  Two never go within #{12} hours of each other, also when a person sent one by hand.
  """

  alias MishkaCommerce.Mail.{Kind, Templates}
  alias MishkaCommerce.Settings

  @left_after "commerce.carts.left_after"
  @first_after "commerce.carts.first_after"
  @last_segment "commerce.carts.last_segment"
  @apart 12

  @type step :: %{
          nth: 1..3,
          email: String.t(),
          after: pos_integer(),
          on?: boolean(),
          switched?: boolean(),
          code: String.t() | nil
        }

  @doc "The keys of the settings, by what they say."
  @spec keys() :: %{left_after: String.t(), first_after: String.t(), last_segment: String.t()}
  def keys, do: %{left_after: @left_after, first_after: @first_after, last_segment: @last_segment}

  @doc "The minutes without a press after which a cart of the store is left."
  @spec left_after(String.t()) :: pos_integer()
  def left_after(site_id), do: Settings.get(@left_after, site_id)

  @doc "The segment the last reminder is for, or nil."
  @spec last_segment(String.t()) :: String.t() | nil
  def last_segment(site_id) do
    case Settings.get(@last_segment, site_id) do
      segment when segment in [nil, ""] -> nil
      segment -> segment
    end
  end

  @doc "The three reminders of the store, the first one first."
  @spec steps(String.t()) :: [step()]
  def steps(site_id) do
    first = Settings.get(@first_after, site_id)
    second = if first < 24, do: 24, else: first + 24
    kinds = Map.new(Kind.own(), &{&1.key, &1})
    templates = Templates.all(site_id)

    for {nth, hours} <- [{1, first}, {2, second}, {3, max(72, second + 24)}] do
      email = "cart#{nth}"
      template = templates[email]

      %{
        nth: nth,
        email: email,
        after: hours,
        on?: Templates.on?(kinds[email], template) and (nth < 3 or last_segment(site_id) != nil),
        switched?: Templates.on?(kinds[email], template),
        code: template && template.code
      }
    end
  end

  @doc """
  The next reminder that goes by itself, with its moment, for a cart that was left at `left_at` and got those of `sent`
  (`%{nth:, inserted_at:}`). nil when none is left.
  """
  @spec next([step()], DateTime.t(), [map()]) :: {step(), DateTime.t()} | nil
  def next(steps, left_at, sent) do
    last = Enum.max_by(sent, & &1.nth, fn -> nil end)

    case Enum.find(steps, &(&1.on? and (last == nil or &1.nth > last.nth))) do
      nil ->
        nil

      step ->
        due = DateTime.add(left_at, step.after, :hour)
        {step, if(last, do: later(due, DateTime.add(last.inserted_at, @apart, :hour)), else: due)}
    end
  end

  defp later(one, other), do: if(DateTime.before?(one, other), do: other, else: one)
end
