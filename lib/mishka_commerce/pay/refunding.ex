# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Refunding do
  @moduledoc """
  Never gives back more than was taken. Each refund is written on its payment, under the payment's lock, before the
  provider is asked, and what is written counts: two refunds at once cannot both have the last of the money. The
  provider's own check is only the second guard.

  A refund goes through three states, by its reference: `asked`; `sent`, when the provider said yes; and `seen`, when an
  answer the provider was asked for later was written, so its sum has the refund (`seen/1`). The first two are counted
  beside the provider's sum. When nobody knows, because it did not answer, it stays `asked`: the same reference is sent
  again and is the same refund there.

  Only an answer that says for certain that nothing moved counts as a no (`MishkaCommerce.Pay.Trouble`), and even that
  one is not believed at once: a refund that was made, and whose answer was lost, is refused when it is sent again, since
  nothing is left. So the payment is read again before a refund is called refused and forgotten. The provider's own list
  says whether it is there, by its reference; for a provider with no list its sum says so. When neither can be read,
  nobody knows, and the refund stays `asked`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Money, Pay}
  alias MishkaCommerce.Pay.{Figures, GoingBack, Keys, Payment, Settling, Tending, Trouble}
  alias MishkaPay.Errors.MissingCredentials
  alias MishkaPay.Provider

  @failed [:failed, :canceled]

  @doc """
  Gives `money` of a payment back, as `MishkaCommerce.Pay.refund/3` says. A refund we refuse ourselves answers a
  sentence, one that the provider did not make its error.
  """
  @spec give(Payment.t(), Money.t() | :all, keyword()) ::
          {:ok, MishkaPay.Refund.t()} | {:error, term()}
  def give(payment, money, opts) do
    reference = Keyword.fetch!(opts, :reference)

    case ask(payment, money, reference) do
      {:ask, minor} ->
        sent(payment, minor, reference, opts)

      {:ask_first, minor} ->
        payment |> sent(minor, reference, opts) |> never_asked(payment, reference)

      {:done, refund} ->
        {:ok, refund}

      {:error, sentence} ->
        {:error, sentence}
    end
  end

  defp sent(payment, minor, reference, opts) do
    {:ok, money} = Money.new(minor, payment.currency)

    attrs =
      Map.merge(
        %{
          provider: payment.provider,
          tenant: payment.tenant,
          payment_id: payment.provider_id,
          amount: Pay.to_pay(money),
          reference: reference
        },
        by_hand(payment, opts)
      )

    Pay.span(:refund, payment, fn ->
      answered(payment, reference, MishkaPay.refund(attrs))
    end)
  end

  defp never_asked({:error, %MissingCredentials{} = error}, payment, reference),
    do: {:error, forgotten(payment, reference, error)}

  defp never_asked(answer, _payment, _reference), do: answer

  defp by_hand(%{provider: provider}, opts) do
    if Keys.by_hand?(provider),
      do: opts |> Keyword.take([:by, :note]) |> Map.new(),
      else: %{}
  end

  defp ask(payment, money, reference) do
    Settling.locked(payment, fn now ->
      case {GoingBack.find(now, reference), amount(now, money)} do
        {nil, {:ok, minor}} ->
          asked(now, reference, minor)

        {%{minor: had} = kept, _any} when money == :all or had == money.minor ->
          again(now, kept)

        {%{}, _another} ->
          {:error, gettext("This refund was asked for with another amount.")}

        {nil, {:error, sentence}} ->
          {:error, sentence}
      end
    end)
  end

  defp amount(%{needs: :not_from_shop}, _money),
    do: {:error, gettext("This payment was not made in this store.")}

  defp amount(payment, :all), do: fits(payment, Figures.left(payment))

  defp amount(%{currency: currency} = payment, %Money{currency: currency, minor: minor}),
    do: fits(payment, minor)

  defp amount(_payment, _money),
    do: {:error, gettext("Money goes back in the currency it was paid in.")}

  defp fits(payment, minor) do
    left = Figures.left(payment)

    cond do
      left == 0 -> {:error, gettext("Nothing is left to give back.")}
      minor < 1 -> {:error, gettext("Say how much to give back.")}
      minor > left -> {:error, too_much(left, payment.currency)}
      true -> {:ok, minor}
    end
  end

  defp too_much(left, currency) do
    {:ok, left} = Money.new(left, currency)
    gettext("Only {$left} is left to give back.", left: Money.format(left))
  end

  defp asked(payment, reference, minor) do
    outside = GoingBack.outside(payment, Pay.refunded(payment).minor)
    write(payment, reference, %{minor: minor, outside: outside})
    {:ask_first, minor}
  end

  defp again(_payment, %{state: "asked", minor: minor}), do: {:ask, minor}

  defp again(payment, kept) do
    case built(payment, kept) do
      {:ok, refund} -> {:done, refund}
      {:error, _never} -> {:error, gettext("Nothing is left to give back.")}
    end
  end

  defp built(payment, %{minor: minor, reference: reference, id: id}) do
    {:ok, amount} = Money.new(minor, payment.currency)

    MishkaPay.Refund.builder(%{
      provider: payment.provider,
      tenant: payment.tenant,
      payment_id: payment.provider_id,
      amount: Pay.to_pay(amount),
      reference: reference,
      id: id
    })
  end

  defp answered(payment, reference, {:ok, %{status: status}}) when status in @failed,
    do: {:error, forgotten(payment, reference, :refused)}

  defp answered(payment, reference, {:ok, %{id: id}} = made) do
    now = DateTime.to_iso8601(DateTime.utc_now())
    Settling.locked(payment, &write(&1, reference, %{state: "sent", id: id, at: now}))
    _read_now_or_by_the_job = Tending.read(payment)
    made
  end

  defp answered(payment, reference, {:error, error}) do
    if Trouble.certain?(error),
      do: refused(payment, reference, error),
      else: {:error, error}
  end

  defp refused(payment, reference, error) do
    with {:ok, now} <- Tending.read(payment),
         {:ok, made} <- made(now, reference) do
      case made do
        nil -> {:error, forgotten(payment, reference, error)}
        refund -> answered(payment, reference, {:ok, refund})
      end
    else
      _nobody_knows ->
        {:error, if(is_struct(error, MissingCredentials), do: error, else: :no_answer)}
    end
  end

  defp forgotten(payment, reference, error) do
    Settling.locked(payment, fn payment ->
      if match?(%{state: "asked"}, GoingBack.find(payment, reference)) do
        kept = GoingBack.drop(payment, reference)
        Settling.write(payment, :system_going_back, %{going_back: kept})
      end
    end)

    error
  end

  defp made(%{provider: provider} = payment, reference) do
    case Provider.capable(provider, :refund_read) do
      {:ok, _it_has_a_list} -> listed(payment, reference, nil)
      {:error, _it_has_none} -> in_sum(payment, reference)
    end
  end

  defp listed(%{provider: provider, tenant: tenant} = payment, reference, from) do
    asked = [payment_id: payment.provider_id, limit: 100, after: from]

    with {:ok, page} <- MishkaPay.list_refunds(provider, tenant, asked) do
      case {Enum.find(page.items, &ours?(&1, reference)), page.next} do
        {nil, nil} -> {:ok, nil}
        {nil, next} -> listed(payment, reference, next)
        {refund, _next} -> {:ok, refund}
      end
    end
  end

  defp ours?(%{reference: reference, status: status}, reference),
    do: status not in @failed

  defp ours?(_another, _reference), do: false

  defp in_sum(payment, reference) do
    case GoingBack.in_sum?(payment, reference, Pay.refunded(payment).minor) do
      true -> built(payment, GoingBack.find(payment, reference))
      false -> {:ok, nil}
      :unknown -> {:error, :no_answer}
    end
  end

  @doc "Marks what was sent before `payment` was read at its provider as seen: the provider's sum has it."
  @spec seen(Payment.t()) :: {:ok, Payment.t()}
  def seen(%Payment{synced_at: read_at} = payment) do
    now = GoingBack.seen(payment, read_at)

    if GoingBack.refunds(%{going_back: now}) == GoingBack.refunds(payment),
      do: {:ok, payment},
      else: {:ok, Settling.write(payment, :system_going_back, %{going_back: now})}
  end

  @doc "Reads a payment again when a refund of it was sent and its sum may not have it."
  @spec look_again(Payment.t()) :: :done | :later
  def look_again(%Payment{} = payment) do
    with true <- GoingBack.sent?(payment),
         {:error, _not_read} <- Tending.read(payment) do
      :later
    else
      _nothing_or_read -> :done
    end
  end

  defp write(payment, reference, changes) do
    Settling.write(payment, :system_going_back, %{
      going_back: GoingBack.put(payment, reference, changes),
      drive_at: DateTime.utc_now()
    })
  end
end
