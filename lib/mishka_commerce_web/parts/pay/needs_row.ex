# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.NeedsRow do
  @moduledoc "The cells of \"Needs you\" (`MishkaCommerce.Pay.Fragments.PaymentNeeds`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerceWeb.Parts.Pay.Words
  alias MishkaPay.Provider

  @acceptable [:no_order, :superseded, :closed]

  @doc "Whether an order may be made of `payment`."
  @spec acceptable?(map()) :: boolean()
  def acceptable?(%{needs: needs, status: status, accepted_at: nil}),
    do: needs in @acceptable and status in [:paid, :authorized]

  def acceptable?(_payment), do: false

  @doc "How much it is, by which provider and when."
  @spec payment(map()) :: Phoenix.LiveView.Rendered.t()
  def payment(payment) do
    assigns = %{
      __changed__: nil,
      amount: Words.amount(payment),
      by: Provider.label_of(payment.provider),
      ago: Localized.ago(payment.provider_created_at)
    }

    ~H"""
    <span class="block text-[13px] font-bold text-[#17161a]">{@amount}</span>
    <span class="block text-[11px] font-medium text-[#6f6d68]">{@by} · {@ago}</span>
    """
  end

  @doc "Why it needs a person."
  @spec why(map()) :: Phoenix.LiveView.Rendered.t()
  def why(payment) do
    assigns = %{
      __changed__: nil,
      words: Words.needs(payment.needs),
      accepted?: payment.accepted_at != nil
    }

    ~H"""
    <span class="text-xs font-medium text-[#3a382f]">
      {@words}
      <span :if={@accepted?} class="font-bold text-[#8a5a00]">{gettext(
        "Accepted. Its order is on the way."
      )}</span>
    </span>
    """
  end
end
