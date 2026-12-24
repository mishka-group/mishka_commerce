# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Changes.GoesOn do
  @moduledoc """
  A person decided that an order goes on though a part of its money is missing. It is kept on the order, and in its history with who
  decided it, why, and how much is missing by then. An order of which nothing came is not such a case, and one that is paid needs
  nobody. What is paid later is counted as ever.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.Helpers.Path

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> Changeset.before_action(&decided/1)
    |> Changeset.after_action(&written(&1, &2, actor))
  end

  defp decided(%{valid?: false} = changeset), do: changeset

  defp decided(%{data: %{paid: paid} = order} = changeset) do
    if Money.positive?(paid) and not Path.cleared?(order),
      do: Changeset.force_change_attribute(changeset, :goes_on_unpaid_at, DateTime.utc_now()),
      else:
        Changeset.add_error(changeset,
          field: :payment_state,
          message: dgettext("errors", "This is for an order of which a part is paid.")
        )
  end

  defp written(changeset, order, actor) do
    facts = %{
      "payment_state" => to_string(order.payment_state),
      "paid" => Amount.kept(order.paid),
      "missing" => order |> Path.missing() |> Amount.kept()
    }

    about = %{words: Changeset.get_argument(changeset, :why), facts: facts}

    with {:ok, _event} <-
           Happened.write(order, :goes_on_unpaid, Map.merge(Happened.done_by(actor), about)),
         do: {:ok, order}
  end
end
