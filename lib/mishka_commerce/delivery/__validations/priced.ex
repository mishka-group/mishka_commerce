# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Validations.Priced do
  @moduledoc """
  What the price of a rate needs for its kind (`MishkaCommerce.Delivery.Kinds`): amounts the currency allows, steps
  that go up. What a plugin's kind asks for is checked as it is kept (`MishkaCommerce.Delivery.Changes.OfItsKind`).
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Delivery.Kinds

  @impl true
  def validate(changeset, _opts, _context) do
    currency = Changeset.get_attribute(changeset, :currency)

    if is_binary(currency) do
      with :ok <- amounts(changeset, currency),
           do: kind(Changeset.get_attribute(changeset, :kind), changeset, currency)
    else
      :ok
    end
  end

  defp amounts(changeset, currency) do
    [price: :price, per_kg: :per_kg, free_from: :cart]
    |> Enum.find(fn {field, what} ->
      Kinds.beyond?(Changeset.get_attribute(changeset, field), what, currency)
    end)
    |> case do
      nil -> :ok
      {field, what} -> too_much(field, what, currency)
    end
  end

  defp too_much(field, what, currency) do
    {:error,
     InvalidAttribute.exception(
       field: field,
       message: dgettext_noop("errors", "is at most %{most}"),
       vars: [most: what |> Kinds.most(currency) |> Amount.words()]
     )}
  end

  defp kind("by_total", changeset, currency),
    do: steps(Changeset.get_attribute(changeset, :steps), currency)

  defp kind(_one_price_or_a_plugins, _changeset, _currency), do: :ok

  defp steps([], _currency) do
    {:error,
     field: :steps,
     message: dgettext_noop("errors", "Add at least one cart amount with its own price.")}
  end

  defp steps(steps, currency) do
    {from, prices} = steps |> Kinds.steps() |> Enum.unzip()

    cond do
      not Enum.all?(from ++ prices, &amount?(&1, currency)) ->
        wrong(dgettext_noop("errors", "Each row needs an amount of the cart and a price."))

      Enum.any?(from, &Money.zero?/1) ->
        wrong(dgettext_noop("errors", "A cart amount is more than 0: the price above is from 0."))

      not rising?(from) ->
        wrong(dgettext_noop("errors", "Each cart amount is above the one before it."))

      Enum.any?(from, &Kinds.beyond?(&1, :cart, currency)) or
          Enum.any?(prices, &Kinds.beyond?(&1, :price, currency)) ->
        wrong(dgettext_noop("errors", "This is more than a delivery can cost."))

      true ->
        :ok
    end
  end

  defp amount?(%Money{currency: own} = amount, currency),
    do: to_string(own) == currency and not Money.negative?(amount)

  defp amount?(_none, _currency), do: false

  defp rising?(amounts) do
    amounts
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.all?(fn [one, next] -> Amount.compare(one, next) == :lt end)
  end

  defp wrong(message), do: {:error, field: :steps, message: message}
end
