# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.FirstCode do
  @moduledoc """
  Writes the code a buyer types, with a new discount. An automatic one has none, and one that was left empty is made, so
  nobody can guess it.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Offers.Codes

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.get_attribute(changeset, :automatic) do
      true -> changeset
      _by_code -> coded(changeset, changeset |> Changeset.get_argument(:code) |> Codes.read())
    end
  end

  defp coded(changeset, nil), do: coded(changeset, Codes.word())

  defp coded(changeset, code) do
    case code =~ ~r/\A[A-Z0-9]{3,20}\z/ do
      true ->
        Changeset.after_action(changeset, &written(&1, &2, code))

      false ->
        Codes.wrong(
          changeset,
          :code,
          dgettext_noop("errors", "is 3 to 20 letters and digits, with no spaces")
        )
    end
  end

  defp written(_changeset, discount, code),
    do: with(:ok <- Codes.write([code], discount), do: {:ok, discount})
end
