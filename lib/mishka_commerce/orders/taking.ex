# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Taking do
  @moduledoc """
  What an order takes as it is placed, in the caller's transaction and in this order for everybody, so two orders never wait on
  each other: the customer, the discounts, the store credit, the stock, and last the number.

  `{:refuse, sentence}` is for the buyer or the person who presses Accept: a code is used up, a thing is sold out. A test order
  takes its number alone.

  ## A typed email opens nothing

  An order of a guest belongs to the customer of its email, so it is counted for them: a code that is once for each buyer and a first
  order are judged by it, against whoever typed it. What is somebody's own is given only to the customer the snapshot names by
  `customer_id`, or the one they were merged into: their store credit, and a discount for one segment. When the one it names is erased
  or not of the store, nobody is named.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.{Amount, Buyers, Offers, Stock}
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Carts.Snapshot
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Money, as: Old
  alias MishkaCommerce.Offers.Discount
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Store.StoreProfile

  @typedoc "The order that takes: `accepted` when a person of the store accepted its payment."
  @type given :: %{
          :id => String.t(),
          :site_id => String.t(),
          :cart_id => String.t() | nil,
          :test => boolean(),
          :accepted => boolean(),
          optional(atom()) => any()
        }

  @typedoc "Whose order it is and whether they were named, its number, and why its discount was written nowhere, when it was not."
  @type taken :: %{
          customer: struct() | nil,
          named: boolean(),
          number: String.t(),
          no_discount: String.t() | nil
        }

  @doc "Takes everything the order needs, or says why it cannot be placed."
  @spec take(given(), Snapshot.t()) :: {:ok, taken()} | {:refuse, String.t()} | {:error, term()}
  def take(given, %Snapshot{} = snapshot) do
    named = named(given, snapshot)
    profile = Ash.read_one!(StoreProfile, tenant: given.site_id, authorize?: false)

    with :ok <- own_currency(snapshot, profile),
         {:ok, customer} <- customer(given, snapshot, named),
         {:ok, no_discount} <- discounts(given, snapshot, customer, named),
         {:ok, _spent} <- credit(given, snapshot, named),
         :ok <- on_sale(given, snapshot),
         {:ok, _hold} <- stock(given, snapshot),
         {:ok, number} <- number(given, profile) do
      {:ok, %{customer: customer, named: named != nil, number: number, no_discount: no_discount}}
    end
  end

  defp own_currency(%{currency: currency}, %{currency: currency}), do: :ok

  defp own_currency(%{currency: another}, %{currency: currency}) do
    {:refuse,
     gettext("This store sells in {$currency}, not in {$another}.",
       currency: currency,
       another: another
     )}
  end

  @doc "What an error of the transaction is to a person: that something is sold out is a refusal, the rest is ours to repair."
  @spec refusal(term()) :: {:refuse, String.t()} | {:error, term()}
  def refusal(%Stock.Short{} = short), do: {:refuse, Stock.Short.message(short)}

  def refusal(%{errors: [_ | _] = errors} = error) do
    case Enum.find(errors, &is_struct(&1, Stock.Short)) do
      nil -> {:error, error}
      short -> refusal(short)
    end
  end

  def refusal(error), do: {:error, error}

  defp named(%{test: false, site_id: site_id}, %{customer_id: "" <> _ = id}),
    do: kept(id, site_id)

  defp named(_given, _nobody), do: nil

  defp customer(%{test: true}, _snapshot, _named), do: {:ok, nil}
  defp customer(%{site_id: site_id}, snapshot, nil), do: by_email(snapshot, site_id)
  defp customer(_given, _snapshot, named), do: {:ok, named}

  defp kept(id, site_id) do
    case Ash.get!(Customer, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      %{merged_into_id: "" <> _ = kept} -> kept(kept, site_id)
      %{erased_at: %DateTime{}} -> nil
      customer -> customer
    end
  end

  defp by_email(%{email: "" <> _ = email} = snapshot, site_id) do
    typed =
      Map.reject(
        %{email: email, name: snapshot.customer_name, language: snapshot.language},
        fn {_name, value} -> is_nil(value) end
      )

    Buyers.enter(typed, site_id)
  end

  defp by_email(_no_email, _site_id), do: {:ok, nil}

  defp discounts(%{test: true}, _snapshot, _customer, _named), do: {:ok, nil}
  defp discounts(_given, %{discounts: nil}, _customer, _named), do: {:ok, nil}
  defp discounts(_given, %{discounts: %{parts: []}}, _customer, _named), do: {:ok, nil}
  defp discounts(_given, _snapshot, nil, _named), do: {:refuse, needs_email()}

  defp discounts(%{accepted: accepted?} = given, snapshot, customer, named) do
    case {used(given, snapshot, customer, named), accepted?} do
      {{:ok, _uses}, _accepted} -> {:ok, nil}
      {{:refuse, sentence}, true} -> {:ok, sentence}
      {{:refuse, sentence}, false} -> {:refuse, sentence}
    end
  end

  defp used(%{id: id, site_id: site_id}, snapshot, customer, named) do
    order = %{
      id: id,
      customer: customer,
      named: named != nil,
      cart: snapshot.discounts.cart,
      sales_minor: snapshot.total_minor,
      orders_before: &placed_before(&1, id, site_id)
    }

    if named == nil and for_a_segment?(snapshot.discounts, site_id),
      do:
        {:refuse, gettext("This discount is for customers the store knows. Sign in to use it.")},
      else: Offers.take(snapshot.discounts, order, site_id)
  end

  defp for_a_segment?(%{parts: parts}, site_id) do
    ids = Enum.map(parts, & &1.discount_id)

    Discount
    |> Ash.Query.filter(id in ^ids and not is_nil(segment_id))
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  defp placed_before(customer_ids, id, site_id) do
    Order
    |> Ash.Query.filter(
      customer_id in ^customer_ids and id != ^id and not test and state != :ended
    )
    |> Ash.count!(tenant: site_id, authorize?: false)
  end

  defp credit(%{test: true}, _snapshot, _named), do: {:ok, nil}
  defp credit(_given, %{credit_minor: 0}, _named), do: {:ok, nil}

  defp credit(_given, _snapshot, nil),
    do: {:refuse, gettext("Only the customer it belongs to can pay with store credit.")}

  defp credit(%{id: id}, %{credit_minor: minor, currency: currency}, customer) do
    amount = Old.at(minor, currency)
    left = Buyers.credit(customer)

    if to_string(left.currency) == currency and Amount.compare(left, amount) != :lt,
      do: Buyers.spend_credit(customer, amount, id),
      else: {:refuse, gettext("The buyer has not enough store credit left.")}
  end

  defp needs_email,
    do: gettext("An order with a discount needs the email of its buyer.")

  defp on_sale(%{test: true}, _snapshot), do: :ok

  defp on_sale(%{site_id: site_id}, snapshot) do
    ids = for %{variant_id: "" <> _ = id} <- snapshot.lines, uniq: true, do: id

    had =
      Variant
      |> Ash.Query.filter(id in ^ids)
      |> Ash.Query.select([:id])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> MapSet.new(& &1.id)

    case Enum.find(snapshot.lines, &(&1.variant_id && &1.variant_id not in had)) do
      nil -> :ok
      %{name: name} -> {:refuse, gettext("{$product} is not sold any more.", product: name)}
    end
  end

  defp stock(%{test: true}, _snapshot), do: {:ok, nil}

  defp stock(%{id: id, site_id: site_id, cart_id: cart_id}, snapshot) do
    lines =
      for %{variant_id: "" <> _ = variant_id, quantity: quantity} <- snapshot.lines,
          do: %{variant_id: variant_id, quantity: quantity}

    Stock.take(lines, site_id, order: id, cart: cart_id)
  end

  defp number(%{site_id: site_id, test: test?}, profile) do
    with {:ok, %{order_prefix: prefix} = store} <-
           Ash.update(profile, %{test: test?},
             action: :system_next_number,
             tenant: site_id,
             authorize?: false
           ) do
      {:ok,
       if(test?, do: test_number(prefix, store), else: "#{prefix}-#{store.last_order_number}")}
    end
  end

  defp test_number(prefix, %{last_test_number: last}),
    do: "#{prefix}-T#{last |> to_string() |> String.pad_leading(4, "0")}"
end
