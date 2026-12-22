# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.AnotherCode do
  @moduledoc """
  Gives a draft the code its seller typed in place of the one it has. The old one is free for the store again. A
  discount that ran keeps its code, since buyers have it.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Offers.Codes

  @impl true
  def change(changeset, _opts, _context) do
    case changeset |> Changeset.get_argument(:new_code) |> Codes.read() do
      nil -> changeset
      code -> typed(changeset, code, Codes.typed?(code))
    end
  end

  defp typed(%{data: %{status: :draft, automatic: false}} = changeset, code, true) do
    Changeset.after_action(changeset, fn _changeset, discount ->
      :ok = Codes.drop_typed(discount)

      case Codes.write([code], discount) do
        :ok -> {:ok, discount}
        {:error, %{errors: errors}} -> {:error, Enum.map(errors, &of_this_field/1)}
      end
    end)
  end

  defp typed(%{data: %{status: :draft, automatic: false}} = changeset, _code, false),
    do: Codes.wrong(changeset, :new_code, Codes.shape())

  defp typed(changeset, _code, _shape) do
    Codes.wrong(
      changeset,
      :new_code,
      dgettext_noop("errors", "can only change while the discount is a draft")
    )
  end

  defp of_this_field(%{field: :code} = error), do: %{error | field: :new_code}
  defp of_this_field(error), do: error
end
