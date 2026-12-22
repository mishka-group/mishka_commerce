# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Moves do
  @moduledoc """
  The one place that changes the state of an attempt to pay (`MishkaCommerce.Pay.Checkout`). The whole life, with
  every event that can arrive, is a table in `docs/handoffs/2026-12-22-getting-paid.md`.

  A move is a compare and set in the database: it happens only from a state it may leave, so a late writer changes
  nothing. `move/3` then answers `{:lost, checkout}` with the row as it is now, and the caller says what is true.

  ## The order of the locks

  **The cart, its attempts by id, then the payments by id.** Everybody who locks two of them keeps to it, orders and
  carts too: a row of the cart or of the order is locked before `MishkaCommerce.Pay.settle/3` is called, never after.
  `cart/3` takes the first two: an advisory lock on the cart's id, since a cart with no attempt has no row to lock,
  then every attempt. A decision that reads more than one row is made in it.
  """

  require Ash.Query

  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.Pay.Checkout

  @paths %{
    opening: [:open, :waiting, :held, :settled, :superseded, :closed],
    open: [:waiting, :held, :settled, :superseded, :closed],
    waiting: [:settled, :closed],
    held: [:settled, :closed],
    superseded: [:waiting, :held, :settled],
    closed: [:waiting, :held, :settled],
    settled: []
  }

  @payable [:opening, :open]

  @doc "The states each state may become."
  @spec paths() :: %{atom() => [atom()]}
  def paths, do: @paths

  @doc "The states an attempt can be paid in."
  @spec payable() :: [atom()]
  def payable, do: @payable

  @doc "Whether a buyer can still pay the attempt and have an order by it."
  @spec payable?(Checkout.t()) :: boolean()
  def payable?(%Checkout{state: state}), do: state in @payable

  @doc """
  Moves `checkout` to the state `to`, and writes `attrs` with it. Nothing is written when it is too late. `from:` names
  the states it may leave, when they are fewer than the paths say.
  """
  @spec move(Checkout.t(), atom(), map(), keyword()) ::
          {:ok, Checkout.t()} | {:lost, Checkout.t()}
  def move(%Checkout{} = checkout, to, attrs \\ %{}, opts \\ []) do
    paths = for {state, next} <- @paths, to in next, do: state
    from = Keyword.get(opts, :from, paths)
    [] = from -- paths

    moved =
      checkout
      |> only()
      |> Ash.Query.filter(state in ^from)
      |> write(:system_move, Map.put(attrs, :state, to), checkout)

    case moved do
      [moved] -> {:ok, moved}
      [] -> {:lost, now(checkout)}
    end
  end

  @doc "Notes that the provider's page `page` must not be paid any more. A job ends it there."
  @spec close_later(Checkout.t(), String.t() | nil) :: :ok
  def close_later(_checkout, nil), do: :ok
  def close_later(checkout, page), do: note(checkout, :system_to_close, %{page: page})

  @doc "Writes one of the notes of the job: `:system_closed` or `:system_looked`. No state changes."
  @spec note(Checkout.t(), atom(), map()) :: :ok
  def note(%Checkout{} = checkout, action, input) do
    checkout |> only() |> write(action, input, checkout)
    :ok
  end

  @doc "The row as it is now."
  @spec now(Checkout.t()) :: Checkout.t()
  def now(%Checkout{id: id, site_id: site_id}),
    do: Ash.get!(Checkout, id, tenant: site_id, authorize?: false)

  @doc """
  Runs `fun` with every attempt of the cart, locked, in one transaction, and answers what it answers. An `{:error,
  _}` of `fun` undoes nothing, neither here nor in a transaction of the caller.
  """
  @spec cart(String.t(), String.t(), ([Checkout.t()] -> answer)) :: {:ok, answer} | :not_written
        when answer: term()
  def cart(site_id, cart_id, fun) do
    decided =
      Ash.transaction(Checkout, fn ->
        repo().query!("SELECT pg_advisory_xact_lock(hashtextextended($1, 0))", ["pay:" <> cart_id])

        answer = site_id |> locked(cart_id) |> fun.()
        {:said, answer}
      end)

    case decided do
      {:ok, {:said, answer}} -> {:ok, answer}
      {:error, _database} -> :not_written
    end
  end

  @doc """
  Stops a caller that holds a transaction open: what comes next asks a provider, which can take seconds, and money that
  moved there would not be undone with it. It is a mistake in the code, so it raises.
  """
  @spec outside!(String.t()) :: :ok
  def outside!(what) do
    if repo().in_transaction?(),
      do:
        raise(
          ArgumentError,
          "MishkaCommerce.Pay.#{what} asks a provider: call it after the commit"
        )

    :ok
  end

  defp locked(site_id, cart_id) do
    Checkout
    |> Ash.Query.filter(cart_id == ^cart_id)
    |> Ash.Query.sort(id: :asc)
    |> Ash.Query.lock(:for_update)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp only(%Checkout{id: id}), do: Ash.Query.filter(Checkout, id == ^id)

  defp write(query, action, input, %{site_id: site_id}) do
    %{records: records} =
      Ash.bulk_update!(query, action, input,
        tenant: site_id,
        authorize?: false,
        strategy: :atomic,
        return_records?: true,
        return_errors?: true,
        notify?: true
      )

    records
  end

  defp repo, do: Info.repo(Checkout, :mutate)
end
