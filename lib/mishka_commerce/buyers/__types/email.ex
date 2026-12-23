# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Buyers.Types.Email do
  @moduledoc """
  An email as a customer's is kept and compared (`MishkaCommerce.Buyers.Helpers.email/1`): `Ann@Bücher.example` and
  `ann@xn--bcher-kva.example` are one mailbox, so they are one value. A row an order or a request keeps has the core's
  own type (`MishkaCmsCore.Accounts.Types.Email`), which does the same and keeps the letters as they were typed.
  """

  use Ash.Type.NewType, subtype_of: :string

  alias MishkaCommerce.Buyers.Helpers

  @impl Ash.Type
  def cast_input(email, constraints) when is_binary(email) or is_struct(email, Ash.CiString),
    do: email |> Helpers.email() |> super(constraints)

  def cast_input(value, constraints), do: super(value, constraints)
end
