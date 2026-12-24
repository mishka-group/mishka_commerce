# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Why do
  @moduledoc "Why a letter did not go, each in one sentence for the person of the store."

  use Gettext, backend: MishkaCmsCore.Gettext

  @reasons [
    :switched_off,
    :no_address,
    :no_test_address,
    :no_longer,
    :no_consent,
    :stopped,
    :no_stop_page,
    :plugin,
    :not_written,
    :not_configured,
    :provider,
    :came_back,
    :complained,
    :not_taken
  ]

  @doc "Every reason there is."
  @spec all() :: [atom()]
  def all, do: @reasons

  @doc "The reason in words."
  @spec text(atom() | nil) :: String.t() | nil
  def text(nil), do: nil
  def text(:switched_off), do: gettext("This email was switched off before it went.")
  def text(:no_address), do: gettext("There is no address to write to.")

  def text(:no_test_address),
    do: gettext("It is of a test order, and no test address is set. The buyer got nothing.")

  def text(:no_longer), do: gettext("It was no longer needed when it was its turn.")
  def text(:no_consent), do: gettext("This buyer did not say yes to emails like this.")
  def text(:stopped), do: gettext("This buyer stopped emails like this.")

  def text(:no_stop_page),
    do:
      gettext(
        "The page where a buyer stops these emails is not shown. Show it on the page Storefront."
      )

  def text(:plugin), do: gettext("A plugin of the store stopped it.")
  def text(:not_written), do: gettext("It could not be written. Look at the text of the email.")
  def text(:not_configured), do: gettext("The store has no email provider that is ready.")
  def text(:provider), do: gettext("The email provider did not take it.")
  def text(:came_back), do: gettext("It came back: nobody has this address.")
  def text(:complained), do: gettext("The buyer marked it as spam. No more adverts go there.")
  def text(:not_taken), do: gettext("This way does not carry this message.")
end
