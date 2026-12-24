# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Refusals do
  @moduledoc "Why a left cart is not reminded, each in one sentence for the person of the store who pressed."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges

  @doc "The changeset, refused for `why`."
  @spec add(Changeset.t(), atom()) :: Changeset.t()
  def add(changeset, why), do: Changeset.add_error(changeset, error(why))

  @doc "The refusal as an error of an action."
  @spec error(atom()) :: Exception.t()
  def error(why), do: InvalidChanges.exception(fields: [:left_at], message: text(why))

  @doc "The sentence."
  @spec text(atom()) :: String.t()
  def text(:not_left), do: gettext("The buyer is back in this cart, or it is an order already.")
  def text(:no_email), do: gettext("This visitor gave no email. Nothing can be sent.")
  def text(:no_consent), do: gettext("This buyer did not say yes to emails like this.")
  def text(:stopped), do: gettext("This buyer stopped emails like this.")

  def text(:no_stop_page),
    do:
      gettext(
        "The page where a buyer stops these emails is not shown. Show it on the page Storefront."
      )

  def text(:bought), do: gettext("This buyer has ordered since. There is nothing to remind of.")
  def text(:enough), do: gettext("This buyer got two reminders of this cart. That is enough.")

  def text(:short),
    do: gettext("Something in the cart is short on the shelf. Fix the stock first.")

  def text(:no_code), do: gettext("This code does not work at the checkout right now.")
  def text(:full), do: gettext("This address got enough emails for today. Try again tomorrow.")
  def text(:off), do: gettext("This email is switched off in the store.")
end
