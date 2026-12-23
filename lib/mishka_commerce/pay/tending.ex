# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Tending do
  @moduledoc """
  What an attempt to pay needs from its provider after it was opened: the pages that must not be paid any more are
  ended there, and one nobody told us about is read. It is called at once where it is needed, and by the job of
  `MishkaCommerce.Pay.Checkout` until the provider answers. Never inside a transaction.

  A provider that has no such call, or says the page is not open, has nothing more to end. Only what a buyer could
  still pay ends with its page: an attempt whose order waits is kept. A payment somebody asked the provider about
  later than this and wrote already is newer than what was read here, and stays.
  """

  require Ash.Query

  alias MishkaCommerce.Pay
  alias MishkaCommerce.Pay.{Checkout, Moves, Payment, Tenant}
  alias MishkaPay.Errors.{Invalid, Rejected, Unsupported}

  @doc "Ends at the provider the pages noted on `checkout`. One it does not answer for stays noted."
  @spec close(Checkout.t()) :: :ok
  def close(%Checkout{} = checkout) do
    now = Moves.now(checkout)
    for page <- now.to_close, ended?(now, page), do: closed(now, page)
    :ok
  end

  defp closed(checkout, page), do: Moves.note(checkout, :system_closed, %{page: page})

  defp ended?(%{provider: provider} = checkout, page) do
    case MishkaPay.expire_checkout(provider, page, tenant(checkout)) do
      {:ok, _ended} -> true
      {:error, %Unsupported{}} -> true
      {:error, %Invalid{}} -> true
      {:error, %Rejected{status: status}} -> status in 400..499 and status not in [401, 403, 429]
      {:error, _not_answered} -> false
    end
  end

  @doc """
  Reads the attempt at its provider as if it had sent a message: a payment on it is written, and one that ended
  there is closed. A declined card is no end: the buyer's page is still there, for another one. Answers the attempt as
  it is after that.
  """
  @spec refresh(Checkout.t()) :: {:ok, Checkout.t()} | {:error, String.t()}
  def refresh(%Checkout{checkout_id: nil} = checkout), do: {:ok, Moves.now(checkout)}

  def refresh(%Checkout{id: id} = checkout) do
    Moves.outside!("refresh/1")
    read = MishkaPay.fetch_checkout(checkout.provider, checkout.checkout_id, tenant(checkout))

    with {:ok, %{reference: ^id} = page} <- Pay.worded(read),
         {:ok, status} <- paid(checkout, page.payment_id) do
      ended? = page.status == :expired or status in [:paid, :canceled, :refunded]
      if page.status == :expired and status in [nil, :failed, :canceled], do: ended(checkout)

      ended_at = if ended?, do: DateTime.utc_now()
      :ok = Moves.note(checkout, :system_looked, %{ended_at: ended_at})
      {:ok, Moves.now(checkout)}
    else
      {:ok, _of_another} -> {:error, Pay.not_open()}
      {:error, sentence} -> {:error, sentence}
    end
  end

  defp ended(checkout) do
    {:ok, _moved} =
      Moves.cart(checkout.site_id, checkout.cart_id, fn _attempts ->
        Moves.move(checkout, :closed, %{}, from: Moves.payable())
      end)
  end

  defp paid(_checkout, nil), do: {:ok, nil}

  defp paid(checkout, payment_id) do
    case read(checkout, payment_id) do
      {:ok, %{status: status}} -> {:ok, status}
      {:error, _not_read} -> {:error, Pay.not_open()}
    end
  end

  @doc """
  Reads a payment at its provider again and writes it, as its message would. `MishkaCommerce.Pay.Trouble` names the
  error.
  """
  @spec read(Payment.t()) :: {:ok, Payment.t()} | {:error, term()}
  def read(%Payment{} = payment), do: read(payment, payment.provider_id)

  defp read(%{provider: provider, site_id: site_id} = of, payment_id) do
    asked = %{provider: provider, payment_id: payment_id, tenant: tenant(of)}

    case Ash.create(Payment, asked, action: :sync, tenant: site_id, authorize?: false) do
      {:ok, payment} -> {:ok, payment}
      {:error, error} -> kept(of, payment_id, error, MishkaPay.Ash.stale?(error))
    end
  end

  defp kept(%{provider: provider, site_id: site_id}, payment_id, _error, true) do
    payment =
      Payment
      |> Ash.Query.filter(provider == ^provider and provider_id == ^payment_id)
      |> Ash.read_one!(tenant: site_id, authorize?: false)

    {:ok, payment}
  end

  defp kept(_of, _payment_id, error, false), do: {:error, error}

  defp tenant(%{site_id: site_id, key_set: key_set}), do: Tenant.name(site_id, key_set)
end
