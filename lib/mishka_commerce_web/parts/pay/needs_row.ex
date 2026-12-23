# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.NeedsRow do
  @moduledoc "The cells of \"Needs you\" (`MishkaCommerce.Pay.Fragments.PaymentNeeds`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Localized
  alias MishkaCommerce.{Amount, Pay}
  alias MishkaCommerce.Pay.Trouble
  alias MishkaCommerce.Permissions
  alias MishkaCommerceWeb.Parts.Pay.Words
  alias MishkaPay.Provider

  @acceptable [:no_order, :superseded, :closed]

  @doc "Whether an order may be made of `payment`. None is once it is given back."
  @spec acceptable?(map()) :: boolean()
  def acceptable?(%{needs: needs, status: status, accepted_at: nil, given_back_at: nil}),
    do: needs in @acceptable and status in [:paid, :authorized]

  def acceptable?(_payment), do: false

  @doc "Whether `actor` may give money back, which asks for a permission beside the one of the page."
  @spec may_give_back?(map() | nil) :: boolean()
  def may_give_back?(actor),
    do: AccessPermissions.match?(actor, %{}, permissions: Permissions.names(:refund))

  @doc "What the page of an order says of it first: it is gone, or it came and is not needed."
  @spec title(map()) :: String.t()
  def title(%{needs: :money_gone} = payment),
    do: gettext("{$amount} of this order is gone", amount: Amount.words(Pay.amount(payment)))

  def title(payment),
    do:
      gettext("{$amount} came that this order does not need",
        amount: Amount.words(Pay.amount(payment))
      )

  @doc "Whether `payment` can be given back, and nobody decided so yet. Never what an order has."
  @spec returnable?(map()) :: boolean()
  def returnable?(%{order_id: "" <> _}), do: false
  def returnable?(payment), do: payment.needs != :money_gone and payment.given_back_at == nil

  @doc "Whether giving `payment` back met a trouble, so a person may have it tried now."
  @spec stuck?(map()) :: boolean()
  def stuck?(payment), do: payment.given_back_at != nil and payment.give_back_trouble != nil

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
      accepted?: payment.accepted_at != nil and payment.given_back_at == nil,
      back: back(payment)
    }

    ~H"""
    <span class="text-xs font-medium text-[#3a382f]">
      {@words}
      <span :if={@accepted?} class="font-bold text-[#8a5a00]">{gettext(
        "Accepted. Its order is on the way."
      )}</span>
      <span
        :if={@back}
        class={["block font-bold", elem(@back, 0)]}
        data-testid="commerce-payments-needs-back"
      >
        {elem(@back, 1)}
      </span>
      <span :if={@back && elem(@back, 2)} class="block text-[11px] text-[#6f6d68]">{elem(@back, 2)}</span>
    </span>
    """
  end

  defp back(%{given_back_at: nil}), do: nil

  defp back(%{give_back_trouble: nil}), do: {"text-[#8a5a00]", gettext("Giving back…"), nil}

  defp back(%{give_back_trouble: :not_in_sum}),
    do: {"text-[#8a5a00]", gettext("Giving back…"), Trouble.sentence(:not_in_sum)}

  defp back(%{give_back_trouble: trouble}) do
    if Trouble.passes?(trouble),
      do:
        {"text-[#8a5a00]", gettext("Giving back…"),
         gettext("The provider has not answered yet. It is asked again by itself.")},
      else:
        {"text-[#b3261e]", gettext("Could not: {$reason}", reason: Trouble.sentence(trouble)),
         nil}
  end
end
