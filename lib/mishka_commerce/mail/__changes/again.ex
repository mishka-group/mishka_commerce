# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.Again do
  @moduledoc """
  A new letter for the same thing, as the one it sends again: to the address the order has by now, or, of no order, to the one the old
  letter had. An order whose buyer was erased gives none.
  While one waits to go, a second press finds that one.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Orders.Order

  @kept [
    :email,
    :channel,
    :order_id,
    :shipment_id,
    :customer_id,
    :request_id,
    :to,
    :name,
    :phone,
    :language,
    :words,
    :test
  ]

  @impl true
  def change(changeset, _opts, _context), do: Changeset.before_action(changeset, &filled/1)

  defp filled(%{tenant: site_id} = changeset) do
    opts = [tenant: site_id, authorize?: false]

    case Ash.get(Letter, Changeset.get_argument(changeset, :letter_id), opts) do
      {:ok, %{trial: false} = letter} ->
        root = letter.again_of || letter.id

        changeset
        |> Changeset.force_change_attributes(Map.take(letter, @kept))
        |> Changeset.force_change_attributes(now(letter, opts))
        |> Changeset.force_change_attribute(:again_of, root)
        |> Changeset.force_change_attribute(:once, "again:#{root}:#{done(root, opts)}")

      _none ->
        Changeset.add_error(changeset,
          field: :letter_id,
          message: dgettext_noop("errors", "This email cannot be sent again.")
        )
    end
  end

  defp now(%{test: true}, _opts), do: %{}
  defp now(%{order_id: nil}, _opts), do: %{}

  defp now(%{order_id: id}, opts) do
    case Ash.get(Order, id, opts) do
      {:ok, order} -> %{to: order.email, name: order.customer_name}
      _gone -> %{to: nil, name: nil, phone: nil}
    end
  end

  defp done(root, opts) do
    Letter
    |> Ash.Query.filter(again_of == ^root and state not in [:waiting, :handed])
    |> Ash.count!(opts)
  end
end
