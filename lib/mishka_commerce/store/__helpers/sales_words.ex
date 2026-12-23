# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Helpers.SalesWords do
  @moduledoc """
  The sentences of `MishkaCommerce.Store.Helpers.ChangeWords` for what a store sells with: its discounts, its payment
  providers and ways to pay, the places it collects tax in, and the steps of its orders.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Offers.Discount
  alias MishkaCommerce.Orders.FlowStep
  alias MishkaCommerce.Pay.{Connection, TaxRegistration, Way}

  @doc "What happened to the record called `name`, or `nil` for a resource or an action that has no sentence here."
  @spec text(module(), atom(), map(), String.t() | nil) :: String.t() | nil
  def text(Discount, action, _data, name), do: discount(action, name || gettext("A discount"))

  def text(Connection, action, data, name),
    do: provider(action, data, name || gettext("A payment provider"))

  def text(Way, action, _data, name), do: way(action, name || gettext("A way to pay"))
  def text(TaxRegistration, action, _data, name), do: tax(action, name || gettext("a place"))
  def text(FlowStep, action, data, name), do: step(action, data, name || gettext("A step"))
  def text(_resource, _action, _data, _name), do: nil

  defp discount(action, name) when action in [:create, :master_create, :duplicate],
    do: gettext("The discount {$name} was made", name: name)

  defp discount(:update, name), do: gettext("The discount {$name} was changed", name: name)
  defp discount(:pause, name), do: gettext("The discount {$name} was paused", name: name)
  defp discount(:resume, name), do: gettext("The discount {$name} runs again", name: name)
  defp discount(:start_now, name), do: gettext("The discount {$name} was started", name: name)

  defp discount(:put_back, name),
    do: gettext("The start of the discount {$name} was taken back", name: name)

  defp discount(:make_codes, name),
    do: gettext("Codes were made for the discount {$name}", name: name)

  defp discount(:drop_codes, name),
    do: gettext("The codes of the discount {$name} were deleted", name: name)

  defp discount(:remove, name), do: gettext("The discount {$name} was deleted", name: name)

  defp discount(:restore, name),
    do: gettext("The discount {$name} was brought back", name: name)

  defp discount(_other, _name), do: nil

  defp provider(action, _data, name) when action in [:connect, :master_connect],
    do: gettext("{$name} was connected", name: name)

  defp provider(:save_keys, _data, name),
    do: gettext("The keys of {$name} were changed", name: name)

  defp provider(:set_mode, %{"mode" => "live"}, name),
    do: gettext("{$name} takes real payments", name: name)

  defp provider(:set_mode, %{"mode" => "test"}, name),
    do: gettext("{$name} takes test payments only", name: name)

  defp provider(:set_mode, _data, name),
    do: gettext("{$name} changed between test and real payments", name: name)

  defp provider(:reconnect, _data, name),
    do: gettext("{$name} takes new payments again", name: name)

  defp provider(:disconnect, _data, name),
    do: gettext("{$name} takes no new payments", name: name)

  defp provider(_other, _data, _name), do: nil

  defp way(:offer, name), do: gettext("{$name} is offered at the checkout", name: name)

  defp way(:withhold, name),
    do: gettext("{$name} is no longer offered at the checkout", name: name)

  defp way(action, name) when action in [:move_up, :move_down, :move_to],
    do: gettext("{$name} was moved among the ways to pay", name: name)

  defp way(:write_buyer_text, name),
    do: gettext("What a buyer reads about {$name} was changed", name: name)

  defp way(_other, _name), do: nil

  defp tax(:collect, name), do: gettext("The store collects tax in {$place}", place: name)
  defp tax(:stop, name), do: gettext("The store collects no more tax in {$place}", place: name)

  defp tax(:forget, name),
    do: gettext("{$place} was taken off the places with tax", place: name)

  defp tax(:write_number, name),
    do: gettext("The tax number of {$place} was changed", place: name)

  defp tax(_other, _name), do: nil

  defp step(action, _data, name) when action in [:add, :master_add],
    do: gettext("{$step} was added to the steps of an order", step: name)

  defp step(:update, _data, name),
    do: gettext("The step {$step} of an order was changed", step: name)

  defp step(:use_first_name, _data, name),
    do: gettext("The step {$step} has its first name again", step: name)

  defp step(:show_to_buyer, %{"buyer_sees" => true}, name),
    do: gettext("The buyer sees the step {$step}", step: name)

  defp step(:show_to_buyer, %{"buyer_sees" => false}, name),
    do: gettext("The step {$step} is hidden from the buyer", step: name)

  defp step(:show_to_buyer, _data, name),
    do: gettext("The step {$step} was shown to the buyer, or hidden", step: name)

  defp step(:move_to, _data, name),
    do: gettext("The step {$step} was moved among the steps of an order", step: name)

  defp step(:remove, _data, name),
    do: gettext("{$step} was taken out of the steps of an order", step: name)

  defp step(:restore, _data, name),
    do: gettext("{$step} is a step of an order again", step: name)

  defp step(_other, _data, _name), do: nil
end
