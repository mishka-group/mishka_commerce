# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Validations.ThroughPay do
  @moduledoc """
  An action that is only half of what a person asked for: `MishkaCommerce.Pay.accept/2` also has the order placed, and
  `MishkaCommerce.Pay.give_back/2` also sends the money. Called by itself it is refused.
  """

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  @context %{through_pay: true}

  @doc "The context `MishkaCommerce.Pay` runs such an action with."
  @spec context() :: map()
  def context, do: @context

  @impl true
  def validate(%{context: %{through_pay: true}}, _opts, _context), do: :ok

  def validate(_changeset, _opts, _context),
    do: {:error, message: gettext("This cannot be done from here.")}

  @impl true
  def atomic(changeset, opts, context), do: validate(changeset, opts, context)
end
