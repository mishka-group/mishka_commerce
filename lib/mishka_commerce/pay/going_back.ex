# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.GoingBack do
  @moduledoc """
  What was asked to be given back of one payment, as its row keeps it (`going_back` of `MishkaCommerce.Pay.Payment`):
  each refund with its reference, how much, and how far it is (`MishkaCommerce.Pay.Refunding`). The row is built through
  this shape, whoever writes it, and read through it (`refunds/1`).
  """

  use GuardedStruct

  guardedstruct authorized_fields: true do
    sub_field :refunds, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :reference, String.t(), enforce: true, derives: "validate(string, not_empty)"
      field :minor, integer(), enforce: true, derives: "validate(integer, min_len=1)"

      field :state, String.t(),
        default: "asked",
        derives: "validate(enum=String[asked::sent::seen])",
        doc: "`sent` once the provider said yes, `seen` once its own sum has it."

      field :id, String.t(),
        derives: "validate(optional=[string])",
        doc: "What the provider calls it."

      field :at, String.t(),
        derives: "validate(optional=[string])",
        doc: "When the provider said yes, as ISO 8601 text."

      field :outside, integer(),
        default: 0,
        derives: "validate(integer, min_len=0)",
        doc: "What the provider's sum had by then that no refund of ours explains."
    end
  end

  @type payment :: %{:going_back => map(), optional(atom()) => any()}

  @doc "Every refund the payment keeps."
  @spec refunds(payment()) :: [struct()]
  def refunds(%{going_back: kept}) do
    {:ok, %{refunds: refunds}} = builder(kept)
    refunds
  end

  @doc "The one asked for as `reference`, or nil."
  @spec find(payment(), String.t()) :: struct() | nil
  def find(payment, reference),
    do: payment |> refunds() |> Enum.find(&(&1.reference == reference))

  @doc "What the payment keeps once `changes` are written to the refund `reference`."
  @spec put(payment(), String.t(), map()) :: map()
  def put(payment, reference, changes) do
    {had, others} = payment |> refunds() |> Enum.split_with(&(&1.reference == reference))
    now = had |> Enum.map(&Map.from_struct/1) |> Enum.reduce(changes, &Map.merge/2)
    kept(others ++ [Map.put(now, :reference, reference)])
  end

  @doc "What the payment keeps without the refund `reference`."
  @spec drop(payment(), String.t()) :: map()
  def drop(payment, reference),
    do: payment |> refunds() |> Enum.reject(&(&1.reference == reference)) |> kept()

  @doc "What the payment keeps once the provider's sum, read at `read_at`, has what was sent before."
  @spec seen(payment(), DateTime.t()) :: map()
  def seen(payment, read_at),
    do: payment |> refunds() |> Enum.map(&in_sum(&1, read_at)) |> kept()

  defp in_sum(%{state: "sent", at: at} = refund, read_at) do
    {:ok, at, _offset} = DateTime.from_iso8601(at)
    if DateTime.compare(at, read_at) == :gt, do: refund, else: %{refund | state: "seen"}
  end

  defp in_sum(refund, _read_at), do: refund

  @doc "Whether the provider said yes to one that its sum may not have."
  @spec sent?(payment()) :: boolean()
  def sent?(payment), do: payment |> refunds() |> Enum.any?(&(&1.state == "sent"))

  @doc "What is asked to be given back and is not in the provider's sum, in the smallest unit."
  @spec minor(payment()) :: non_neg_integer()
  def minor(payment),
    do: payment |> refunds() |> Enum.reject(&(&1.state == "seen")) |> Enum.sum_by(& &1.minor)

  @doc """
  Whether a payment that `refunded` minor units went back of has the refund `reference` in it, though its answer was
  lost. Another refund whose answer was lost too may be the one it is: then nobody knows.
  """
  @spec in_sum?(payment(), String.t(), non_neg_integer()) :: boolean() | :unknown
  def in_sum?(payment, reference, refunded) do
    {[ours], others} = payment |> refunds() |> Enum.split_with(&(&1.reference == reference))
    {open, known} = Enum.split_with(others, &(&1.state == "asked"))
    more = refunded - ours.outside - Enum.sum_by(known, & &1.minor)

    cond do
      more < ours.minor -> false
      more - Enum.sum_by(open, & &1.minor) < ours.minor -> :unknown
      true -> true
    end
  end

  @doc "What went back of a payment by nobody of ours, of the `refunded` minor units of its provider's sum."
  @spec outside(payment(), non_neg_integer()) :: non_neg_integer()
  def outside(payment, refunded) do
    seen = for %{state: "seen", minor: minor} <- refunds(payment), do: minor
    max(refunded - Enum.sum(seen), 0)
  end

  defp kept(refunds), do: %{refunds: Enum.map(refunds, &plain/1)}

  defp plain(%_refund{} = refund), do: Map.from_struct(refund)
  defp plain(refund), do: refund
end
