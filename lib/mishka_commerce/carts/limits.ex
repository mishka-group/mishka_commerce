# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Limits do
  @moduledoc """
  How much one visitor may ask of a cart: sixty presses a minute, ten of them to pay, fifty different things and 999 of each. They keep a
  script from filling a store with carts and a provider with pages, and no buyer meets them.
  """

  alias MishkaCmsCore.Runtime.States.RateLimitState
  alias MishkaCommerce.Carts.Who

  @window :timer.minutes(1)
  @presses 60
  @pays 10
  @lines 50
  @units 999

  @doc "The most different things in a cart."
  @spec lines() :: pos_integer()
  def lines, do: @lines

  @doc "The most of one thing in a cart."
  @spec units() :: pos_integer()
  def units, do: @units

  @doc "Counts a press of this person, `:pay` or any other."
  @spec press(Who.t(), :press | :pay) :: :ok | :too_many
  def press(%Who{site_id: site_id} = who, kind \\ :press) do
    most = if kind == :pay, do: @pays, else: @presses

    case RateLimitState.hit({:commerce_cart, kind, site_id, Who.name(who)}, @window, most) do
      {:allow, _count} -> :ok
      {:deny, _wait} -> :too_many
    end
  end
end
