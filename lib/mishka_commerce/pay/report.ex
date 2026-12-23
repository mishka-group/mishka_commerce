# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Report do
  @moduledoc """
  What the payments of a store came to in the last 30 days, for its pages: how much went through, how often, what the
  providers took and why some failed. It is the action `:report` of `MishkaCommerce.Pay.Payment`, so who may read the
  payments may read it:

      report = MishkaCommerce.payment_report!(tenant: site_id, actor: user)
      Report.sums(report, &(&1.provider == "stripe"))
      #=> %{through: 41, failed: 3, rate: 0.93, paid: %Money{}, fees: %Money{}, back: %Money{}}

  `paid` is what the providers took. Money that is only held went through, and is no part of it until it is taken; of a
  payment that was taken in part, the part counts.

  A page that has the report hands it to the rows it reads (`known/1`), so they do not ask for it again.

  Only real money of this store counts (the calculation `sale?` of `MishkaCommerce.Pay.Payment`). An amount in a
  currency the store charged in before is counted as a payment and left out of the sums. One query answers all of it. It
  is written with Ecto over a query of Ash, since Ash has no "group by". Such a query is of every store until its filter names
  one: a tenant alone narrows only what an action reads.
  """

  import Ecto.Query, only: [exclude: 2, from: 2]

  require Ash.Query

  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Pay.Payment

  @taken [:paid, :partially_refunded, :refunded]
  @through [:authorized | @taken]
  @reasons [:declined, :bank_check, :no_money, :another]
  @no_money ~w(insufficient_funds withdrawal_count_limit_exceeded card_velocity_exceeded)
  @declined ~w(card_declined generic_decline do_not_honor do_not_try_again call_issuer expired_card incorrect_cvc
               invalid_cvc incorrect_number invalid_number invalid_account lost_card stolen_card pickup_card
               restricted_card card_not_supported transaction_not_allowed not_permitted try_again_later fraudulent
               declined instrument_declined)

  @typedoc "Why a payment did not go through."
  @type reason :: :declined | :bank_check | :no_money | :another

  @typedoc "The payments of a store, grouped, with the currency its amounts are summed in."
  @type t :: %{currency: String.t(), groups: [map()]}

  @doc "The report of the store, whose amounts are summed in the currency it charges in."
  @spec of(String.t()) :: t()
  def of(site_id) do
    %{currency: currency} = MishkaCommerce.public_store_profile!(tenant: site_id)
    %{currency: currency, groups: groups(site_id)}
  end

  @doc "What a page that has the `report` already hands to a read of `ProviderRow` or `WayRow`, so it is not made again."
  @spec known(t()) :: map()
  def known(report), do: %{pay_report: report}

  @doc "The report a read was handed, or one that is read as `scope` says."
  @spec for_rows(Ash.Query.t(), keyword()) :: t()
  def for_rows(%{context: %{pay_report: report}}, _scope), do: report
  def for_rows(_query, scope), do: MishkaCommerce.payment_report!(scope)

  defp groups(site_id) do
    {:ok, sales} =
      Payment
      |> Ash.Query.filter(site_id == ^site_id and sale?)
      |> Ash.Query.set_tenant(site_id)
      |> Ash.Query.unset(:sort)
      |> Ash.Query.data_layer_query()

    query =
      from(payment in exclude(sales, :select),
        group_by: [
          payment.provider,
          payment.way,
          payment.status,
          payment.failure_code,
          payment.risk_level,
          payment.currency
        ],
        select: %{
          provider: payment.provider,
          way: payment.way,
          status: payment.status,
          failure_code: payment.failure_code,
          risk_level: payment.risk_level,
          currency: payment.currency,
          count: count(payment.id),
          amount: sum(coalesce(payment.amount_captured, payment.amount)),
          refunded: sum(payment.amount_refunded),
          fees: type(sum(fragment("(?).amount", payment.fee)), :decimal)
        }
      )

    Info.repo(Payment, :read).all(query)
  end

  @doc "The sums of the groups `which` says yes to, every one when it is not said."
  @spec sums(t(), (map() -> boolean())) :: map()
  def sums(%{currency: currency, groups: groups}, which \\ fn _every -> true end) do
    groups = Enum.filter(groups, which)
    through = Enum.filter(groups, &(&1.status in @through))
    failed = groups |> Enum.filter(&(&1.status == :failed)) |> count()
    ours = Enum.filter(through, &(&1.currency == currency and &1.status in @taken))

    %{
      through: count(through),
      failed: failed,
      rate: rate(count(through), failed),
      paid: money(ours, :amount, currency),
      back: money(ours, :refunded, currency),
      fees: money(ours, :fees, currency)
    }
  end

  defp count(groups), do: Enum.sum_by(groups, & &1.count)

  defp rate(0, 0), do: nil
  defp rate(through, failed), do: through / (through + failed)

  defp money(groups, field, currency) do
    groups
    |> Enum.map(&(Map.fetch!(&1, field) || 0))
    |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
    |> then(&Amount.of(currency, &1))
  end

  @doc "The part one amount is of another of the same currency, between 0 and 1. Nothing while there is no money."
  @spec share(Money.t(), Money.t()) :: float() | nil
  def share(%Money{} = some, %Money{} = all) do
    if Money.zero?(all),
      do: nil,
      else: some.amount |> Decimal.div(all.amount) |> Decimal.to_float()
  end

  @doc "The part `some` is of `all`, between 0 and 1. Nothing while there are none."
  @spec part(non_neg_integer(), non_neg_integer()) :: float() | nil
  def part(_some, 0), do: nil
  def part(some, all), do: some / all

  @doc "How many payments failed for each reason, in the order a page lists them. They add up to the failed ones."
  @spec reasons(t()) :: [{reason(), non_neg_integer()}]
  def reasons(%{groups: groups}) do
    counted =
      groups
      |> Enum.filter(&(&1.status == :failed))
      |> Enum.group_by(&reason(&1.failure_code), & &1.count)

    for reason <- @reasons, do: {reason, Enum.sum(Map.get(counted, reason, []))}
  end

  @doc "How many payments the providers stopped because they looked too risky."
  @spec blocked(t()) :: non_neg_integer()
  def blocked(%{groups: groups}),
    do: groups |> Enum.filter(&(&1.status == :failed and &1.risk_level == "highest")) |> count()

  @doc "The reason a provider's word stands for."
  @spec reason(String.t() | nil) :: reason()
  def reason(nil), do: :another

  def reason(word) do
    word = String.downcase(word)

    cond do
      word in @no_money ->
        :no_money

      word =~ "authenticat" or word =~ "3d_secure" or word == "payer_action_required" ->
        :bank_check

      word in @declined ->
        :declined

      true ->
        :another
    end
  end
end
