# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.WhyNot do
  @moduledoc """
  Why a code does not count, in plain words.

  A code the store has not, one that is a draft, one that is switched off and one that has not started all say the
  same `sentence`, so who guesses codes learns nothing from the answer. `told_staff` is the whole reason, for the page
  of the discount alone.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerce.Offers.Offer

  @unsaid [:unknown, :draft, :off, :scheduled]

  guardedstruct do
    field :reason, atom(), enforce: true
    field :sentence, String.t(), enforce: true
    field :told_staff, String.t(), enforce: true
  end

  @doc "Whether the answer to this reason is the one a wrong code gets, so it counts as a guess."
  @spec wrong?(t() | nil) :: boolean()
  def wrong?(%__MODULE__{reason: reason}), do: reason in @unsaid
  def wrong?(nil), do: false

  @doc "The words for `reason`. `about` is the offer; `short` what the cart still lacks, for `:cart_from`."
  @spec new(atom(), Offer.t() | nil, Money.t() | nil) :: t()
  def new(reason, about \\ nil, short \\ nil) do
    whole = words(reason, about, short)
    said = if reason in @unsaid, do: words(:unknown, nil, nil), else: whole
    {:ok, why_not} = builder(%{reason: reason, sentence: said, told_staff: whole})
    why_not
  end

  defp words(:unknown, _offer, _short),
    do: gettext("This code does not work right now. Check how it is written.")

  defp words(:draft, _offer, _short), do: gettext("This code is not started yet.")
  defp words(:off, _offer, _short), do: gettext("This code is paused right now.")

  defp words(:scheduled, %{starts_on: %Date{} = day}, _short),
    do: gettext("This code starts on {$day}.", day: Localized.date(day))

  defp words(:scheduled, _offer, _short), do: gettext("This code is not started yet.")
  defp words(:ended, _offer, _short), do: gettext("This code has ended.")
  defp words(:used_up, _offer, _short), do: gettext("This code was used up.")
  defp words(:code_used, _offer, _short), do: gettext("This code was used already.")
  defp words(:not_yours, _offer, _short), do: gettext("This code is not for this account.")
  defp words(:not_first, _offer, _short), do: gettext("This code is for a first order.")
  defp words(:used_before, _offer, _short), do: gettext("You used this code before.")

  defp words(:cart_from, _offer, short),
    do: gettext("Add {$amount} more to use this.", amount: Money.format(short))

  defp words(:nothing_fits, _offer, _short),
    do: gettext("Nothing in this cart is part of this offer.")

  defp words(:saves_nothing, _offer, _short),
    do: gettext("This code takes nothing off this cart.")

  defp words(:free_delivery, _offer, _short),
    do: gettext("This cart has free delivery, so it takes no code.")

  defp words(:delivery_saves_more, _offer, _short),
    do: gettext("Free delivery saves more than this code here, so the code is left out.")

  defp words(:saves_less, _offer, _short),
    do: gettext("Another discount saves as much or more here, so the code is left out.")

  defp words(:refused, %{refusal: sentence}, _short) when is_binary(sentence), do: sentence
  defp words(:refused, _offer, _short), do: gettext("This code cannot be used here.")

  defp words(:slow_down, _offer, _short),
    do: gettext("Too many tries. Wait a few minutes, then try again.")

  defp words(:guarded, _offer, _short),
    do:
      gettext(
        "Too many wrong codes were typed in this store just now. Sign in to use yours, or try again in a few minutes."
      )

  defp words(:price_changed, _offer, _short),
    do: gettext("The price changed meanwhile. Look at the new total.")

  defp words(:no_longer, %{name: name}, _short),
    do:
      gettext("\"{$name}\" does not count for this order any more. Look at the new total.",
        name: name
      )
end
