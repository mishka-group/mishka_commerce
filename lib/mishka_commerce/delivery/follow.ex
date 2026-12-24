# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Follow do
  @moduledoc """
  Keeps an order at the step its parcels brought it to (`MishkaCommerce.Delivery.Helpers.Parcels.step/2`): Packed once every piece is in a parcel, Shipped once every
  parcel left, Delivered once the buyer has them all, and back when one is opened again or taken back.

  It runs in the transaction of what happened to the parcel, with the order locked first, so the two are never of another opinion. The plugins are asked
  before that transaction (`ask/2`), as for every step. What a courier says has happened already, so nobody is asked and nobody can refuse it.

  An order on hold does not move, and one that ended never does. The parcel moves all the same when the courier says so, and the order catches up as it is
  released.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Delivery.{Box, Shipment}
  alias MishkaCommerce.Delivery.Helpers.Parcels
  alias MishkaCommerce.Events
  alias MishkaCommerce.Orders.Changes.Reach
  alias MishkaCommerce.Orders.{Flow, Order}
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Resources.Changes.Ask

  @typedoc "The step the plugins let the order go to, `nil` when it was to stay, or `:told` for what happened already."
  @type asked :: String.t() | nil | :told

  @doc "The order with its lines, held until the transaction ends with `lock?: true`."
  @spec order(String.t(), String.t(), keyword()) :: struct() | nil
  def order(id, site_id, opts \\ []) do
    lock = if opts[:lock?], do: [lock: :for_update], else: []
    scope = [tenant: site_id, authorize?: false, not_found_error?: false]

    with %Order{} = order <- Ash.get!(Order, id, scope ++ lock),
         do: Ash.load!(order, :lines, tenant: site_id, authorize?: false)
  end

  @doc "The parcels of an order with what is in them, in their order."
  @spec parcels(String.t(), String.t()) :: [struct()]
  def parcels(order_id, site_id) do
    Shipment
    |> Ash.Query.filter(order_id == ^order_id)
    |> Ash.Query.sort(part: :asc)
    |> Ash.Query.load(:lines)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc "The boxes of the store, the usual one first, for whoever packs."
  @spec boxes(String.t()) :: [struct()]
  def boxes(site_id) do
    Box
    |> Ash.Query.filter(is_nil(removed_at))
    |> Ash.Query.sort(usual: :desc, name: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  @doc "Whether the order may be packed and sent now, or the sentence that says why not."
  @spec may(struct()) :: :ok | {:error, Exception.t()}
  def may(order) do
    with {:refuse, sentence} <- order |> Flow.steps_with() |> Path.may_go(order),
         do: refused(sentence)
  end

  @doc "Whether the order may move at all, whatever its money: it is not on hold and not over."
  @spec free(struct()) :: :ok | {:error, Exception.t()}
  def free(order) do
    with {:refuse, sentence} <- Path.free(order), do: refused(sentence)
  end

  @doc "Asks the plugins about the step the parcels would bring the order to. Before the transaction."
  @spec ask(struct(), [struct()]) :: {:ok, asked()} | {:error, Exception.t()}
  def ask(order, parcels) do
    case towards(order, parcels) do
      {:on, step} -> with :ok <- Reach.ask(order, step), do: {:ok, step.key}
      _back_or_there -> {:ok, nil}
    end
  end

  @doc "Brings the order to where its parcels are. In the transaction of the parcel, by `actor`."
  @spec follow(String.t(), String.t(), asked(), map() | nil) :: :ok | {:error, term()}
  def follow(order_id, site_id, asked, actor) do
    order = order(order_id, site_id)

    case towards(order, parcels(order_id, site_id)) do
      :there ->
        :ok

      {way, %{key: key}} when way == :back or asked in [key, :told] ->
        case Ash.update(order, %{to: key},
               action: :system_follow,
               tenant: site_id,
               actor: actor,
               authorize?: false,
               context: Ask.told(Events.order_before_step())
             ) do
          {:ok, _order} -> :ok
          {:error, error} -> {:error, error}
        end

      {:on, _nobody_was_asked} ->
        refused(gettext("Somebody packed a part of this order at the same moment. Press again."))
    end
  end

  defp towards(%{state: state}, _parcels) when state in [:on_hold, :ended], do: :there

  defp towards(%{lines: lines} = order, parcels) do
    if Parcels.sent?(lines) and parcels != [],
      do: order |> Flow.steps_with() |> Path.towards(order, Parcels.step(lines, parcels)),
      else: :there
  end

  @doc "The refusal of a thing done to a parcel, as its page shows it."
  @spec refused(String.t(), atom()) :: {:error, Exception.t()}
  def refused(sentence, field \\ :state),
    do: {:error, InvalidChanges.exception(fields: [field], message: sentence)}
end
