# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Codes do
  @moduledoc """
  The words of codes: how a typed one is read, and how the ones nobody can guess are made.

  Every made code comes from `word/0`: one of the many (with a prefix and a dash before it), one that was left empty,
  and the code of a copy. It is ten characters of 31, drawn by the system's strong random source: 819 million million,
  or 49 bits. Somebody who may try a million codes a day finds one of 5,000 after some 450 years, so the code itself is
  what keeps it, and the limits on tries only help. No made code is worked out from another one.

  The letters that look like a digit (I, L, O) and the digits 0 and 1 are left out, since a person reads the code off a
  card.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Offers.DiscountCode

  @letters ~c"ABCDEFGHJKMNPQRSTUVWXYZ23456789"
  @long 10
  @most 5_000
  @at_once 500

  @doc "The most of the many one discount can carry."
  @spec most() :: pos_integer()
  def most, do: @most

  @doc "The most of the many that are written in one transaction, while an order of the discount waits."
  @spec at_once() :: pos_integer()
  def at_once, do: @at_once

  @doc "A code as it is kept and compared: in capitals, with no blanks around it."
  @spec read(term()) :: String.t() | nil
  def read(text) when is_binary(text) do
    case text |> String.trim() |> String.upcase() do
      "" -> nil
      code -> code
    end
  end

  def read(_nothing), do: nil

  @doc "Whether a code is one a seller may type."
  @spec typed?(String.t()) :: boolean()
  def typed?(code), do: code =~ ~r/\A[A-Z0-9]{3,20}\z/

  @doc "What a seller may type, as the message of a field."
  @spec shape() :: String.t()
  def shape, do: dgettext_noop("errors", "is 3 to 20 letters and digits, with no spaces")

  @doc "`count` different codes that start with `prefix`."
  @spec made(String.t(), pos_integer()) :: [String.t()]
  def made(prefix, count) do
    fn -> prefix <> "-" <> word() end
    |> Stream.repeatedly()
    |> Stream.uniq()
    |> Enum.take(count)
  end

  @doc """
  A code nobody can guess: ten characters of 31. A byte from 248 on, which is 31 times 8, is drawn again, so every
  character is as likely as the next.
  """
  @spec word() :: String.t()
  def word do
    fn -> :crypto.strong_rand_bytes(1) end
    |> Stream.repeatedly()
    |> Stream.filter(fn <<byte>> -> byte < 248 end)
    |> Enum.take(@long)
    |> Enum.map_join(fn <<byte>> -> <<Enum.at(@letters, rem(byte, 31))>> end)
  end

  @doc "Writes the codes of a discount. The store has one of them already: an error of the field `code`."
  @spec write([String.t()], struct(), map()) :: :ok | {:error, term()}
  def write(codes, %{id: id, site_id: site_id}, about \\ %{}) do
    result =
      codes
      |> Stream.map(&Map.merge(about, %{code: &1, discount_id: id}))
      |> Ash.bulk_create(DiscountCode, :system_make,
        tenant: site_id,
        authorize?: false,
        return_errors?: true,
        stop_on_error?: true
      )

    case result do
      %{status: :success} -> :ok
      %{errors: errors} -> {:error, Ash.Error.to_error_class(errors)}
    end
  end

  @doc "Whether another discount of the store has codes with this prefix."
  @spec prefix_taken?(String.t(), String.t(), String.t()) :: boolean()
  def prefix_taken?(prefix, discount_id, site_id) do
    DiscountCode
    |> Ash.Query.filter(batch == ^prefix and discount_id != ^discount_id and is_nil(retired_at))
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc """
  Gives the codes of a discount back to the store at the moment `to`, or takes the ones given back at `from` again
  (`to` nil).
  """
  @spec retire(struct(), DateTime.t() | nil, DateTime.t() | nil) :: :ok | {:error, term()}
  def retire(%{id: id, site_id: site_id}, from, to) do
    result =
      DiscountCode
      |> Ash.Query.filter(discount_id == ^id)
      |> given_back(from)
      |> Ash.bulk_update(:system_retire, %{retired_at: to},
        tenant: site_id,
        authorize?: false,
        strategy: [:atomic, :stream],
        return_errors?: true
      )

    case result do
      %{status: :success} -> :ok
      %{errors: errors} -> {:error, Ash.Error.to_error_class(errors)}
    end
  end

  defp given_back(query, nil), do: Ash.Query.filter(query, is_nil(retired_at))
  defp given_back(query, at), do: Ash.Query.filter(query, retired_at == ^at)

  @doc "Takes the many codes of a discount away. One an order used stays, retired, since the order names it."
  @spec drop_batch(struct()) :: :ok
  def drop_batch(discount), do: drop(discount, true)

  @doc "Takes the one code away that is not of the many, in the same way."
  @spec drop_typed(struct()) :: :ok
  def drop_typed(discount), do: drop(discount, false)

  defp drop(%{id: id, site_id: site_id}, batch?) do
    opts = [tenant: site_id, authorize?: false, return_errors?: true]

    many =
      Ash.Query.filter(
        DiscountCode,
        discount_id == ^id and is_batch == ^batch? and is_nil(retired_at)
      )

    %{status: :success} =
      many
      |> Ash.Query.filter(uses_count == 0)
      |> Ash.bulk_destroy(:system_drop, %{}, opts)

    %{status: :success} =
      Ash.bulk_update(many, :system_retire, %{retired_at: DateTime.utc_now()}, opts)

    :ok
  end

  @doc "Reads a code by its words, with its discount, or nothing."
  @spec find(String.t(), String.t()) :: struct() | nil
  def find(code, site_id) do
    DiscountCode
    |> Ash.Query.filter(code_is(text: ^code) and is_nil(retired_at))
    |> Ash.Query.load(discount: [:state, :segment])
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  @doc "A changeset with an error of a field, for the changes that write codes."
  @spec wrong(Changeset.t(), atom(), String.t()) :: Changeset.t()
  def wrong(changeset, field, message),
    do: Changeset.add_error(changeset, field: field, message: message)
end
