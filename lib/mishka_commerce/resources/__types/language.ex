# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Types.Language do
  @moduledoc """
  The code of a language in the one form the CMS keeps (`MishkaCmsCore.Runtime.Languages.canonical/1`): `PT_br` is `pt-BR`.
  A code nobody knows stays as it was given, for the validation of the field to refuse. 35 characters are the longest tag
  BCP 47 asks a system to hold.
  """

  use Ash.Type.NewType, subtype_of: :string, constraints: [max_length: 35]

  alias MishkaCmsCore.Runtime.Languages

  @impl Ash.Type
  def cast_input(code, constraints) when is_binary(code),
    do: code |> known() |> super(constraints)

  def cast_input(value, constraints), do: super(value, constraints)

  @doc "`code` in the form it is kept in."
  @spec known(String.t()) :: String.t()
  def known(code) do
    case Languages.canonical(code) do
      {:ok, known} -> known
      :error -> code
    end
  end
end
