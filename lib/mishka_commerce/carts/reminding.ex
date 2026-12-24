# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Reminding do
  @moduledoc """
  Whether a left cart may be reminded, and what goes. The job of the rule and a person who presses ask the same questions, and the
  email asks once more as it leaves (`still?/1`, `agreed?/1`).

  Nobody is written to who did not say yes to news: with the box at the checkout, whose words the cart keeps, or as a customer. A yes that was
  taken back since counts as a no, whatever the cart says. Who pressed "Stop these emails" gets none either.
  """

  require Ash.Query

  alias MishkaCommerce.{Buyers, Stock}
  alias MishkaCommerce.Buyers.{Consent, Customer, Segment, Segments}
  alias MishkaCommerce.Carts.{Cart, Recovery}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Mail.LinkPages
  alias MishkaCommerce.Offers.{Codes, Discount, DiscountCode}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Store.Mailboxes

  @by_hand 2
  @most_codes 50

  @type why_not ::
          :not_left
          | :no_email
          | :no_consent
          | :stopped
          | :no_stop_page
          | :bought
          | :enough
          | :short

  @doc "Why nobody may be written to about the cart, or nil. Its lines and reminders are loaded. It asks the stock, so no transaction is open."
  @spec why_not(Cart.t()) :: why_not() | nil
  def why_not(%{site_id: site_id} = cart) do
    Enum.find_value(
      [
        {:not_left, fn -> not left?(cart) end},
        {:no_email, fn -> cart.email in [nil, ""] end},
        {:no_consent, fn -> not agreed?(cart) end},
        {:stopped, fn -> Mailboxes.quiet?(cart.email, site_id) end},
        {:no_stop_page, fn -> not LinkPages.stoppable?(site_id) end},
        {:bought, fn -> bought?(cart) end},
        {:short, fn -> Stock.lacking(cart.lines, site_id, cart: cart.id) != [] end}
      ],
      fn {why, so?} -> if so?.(), do: why end
    )
  end

  @doc "The number of the next reminder a person may send, or nil after #{@by_hand}."
  @spec by_hand([map()]) :: 1..2 | nil
  def by_hand(reminders) do
    nth = Enum.max([0 | Enum.map(reminders, & &1.nth)]) + 1
    if nth <= @by_hand, do: nth
  end

  @doc "Whether the reminder the rule has due is for this buyer: the last one is for one segment alone."
  @spec for_them?(Recovery.step(), Cart.t()) :: boolean()
  def for_them?(%{nth: 3}, %{site_id: site_id} = cart) do
    with "" <> id <- Recovery.last_segment(site_id),
         {:ok, %Segment{} = segment} <-
           Ash.get(Segment, id, tenant: site_id, authorize?: false, not_found_error?: false),
         %Customer{} = customer <- customer(cart) do
      Segments.holds?(segment, customer)
    else
      _nobody -> false
    end
  end

  def for_them?(_step, _cart), do: true

  @doc "The code when it works at the checkout of the store right now, else nil."
  @spec works(String.t() | nil, String.t()) :: String.t() | nil
  def works(code, _site_id) when code in [nil, ""], do: nil

  def works(code, site_id) do
    case Codes.find(code, site_id) do
      %{discount: %{state: :on}} -> code
      _gone_or_off -> nil
    end
  end

  @doc "The newest codes a seller typed that work at the checkout right now, each with its discount, #{@most_codes} at most."
  @spec codes(String.t()) :: [{String.t(), Discount.t()}]
  def codes(site_id) do
    typed = Ash.Query.filter(DiscountCode, is_nil(retired_at) and is_nil(batch))

    discounts =
      Discount
      |> Ash.Query.filter(state == :on and has_code)
      |> Ash.Query.load(codes: typed)
      |> Ash.Query.sort(inserted_at: :desc)
      |> Ash.Query.limit(@most_codes)
      |> Ash.read!(tenant: site_id, authorize?: false)

    for %{codes: codes} = discount <- discounts, %{code: code} <- codes, do: {code, discount}
  end

  @doc "Whether the reminder of the cart `id` is still right as it leaves."
  @spec still?(String.t(), String.t()) :: boolean()
  def still?(id, site_id) do
    case of(id, site_id) do
      nil -> false
      cart -> left?(cart) and not bought?(cart)
    end
  end

  @doc "The cart `id` with its lines and reminders, or nil."
  @spec of(String.t(), String.t()) :: Cart.t() | nil
  def of(id, site_id) do
    Ash.get!(Cart, id,
      tenant: site_id,
      authorize?: false,
      error?: false,
      load: [:lines, :reminders, :done?]
    )
  end

  defp left?(%{state: state, left_at: left_at, done?: done?}),
    do: state == :open and left_at != nil and not done?

  defp bought?(%{left_at: left_at, site_id: site_id} = cart) do
    case customer(cart) do
      nil ->
        false

      customer ->
        Order
        |> Ash.Query.filter(
          customer_id in ^Buyers.ids(customer) and placed_at > ^left_at and not test
        )
        |> Ash.exists?(tenant: site_id, authorize?: false)
    end
  end

  @doc "Whether the buyer of the cart said yes to news by email, and did not take it back."
  @spec agreed?(Cart.t()) :: boolean()
  def agreed?(%{agreed_to: agreed_to} = cart) do
    case customer(cart) do
      nil ->
        agreed_to != nil

      customer ->
        Buyers.agreed?(customer, :email) or (agreed_to != nil and not took_back?(customer))
    end
  end

  defp took_back?(%{id: id, site_id: site_id}) do
    Consent
    |> Ash.Query.filter(customer_id == ^id and kind == :email and not is_nil(withdrawn_at))
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc "The customer of the store the cart is of: of its account, else the one with the email that was typed."
  @spec customer(Cart.t()) :: Customer.t() | nil
  def customer(%{user_id: "" <> user_id, site_id: site_id} = cart) do
    Customer
    |> Ash.Query.filter(user_id == ^user_id and is_nil(erased_at) and is_nil(merged_into_id))
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> Kernel.||(typed(cart))
  end

  def customer(cart), do: typed(cart)

  defp typed(%{email: email}) when email in [nil, ""], do: nil
  defp typed(%{email: email, site_id: site_id}), do: Buyers.with_email(email, site_id)

  @doc "What the buyer is called, as far as anybody knows."
  @spec name(Cart.t(), Customer.t() | nil) :: String.t() | nil
  def name(cart, customer),
    do: Shapes.at(cart.ship_to || %{}, :name) || (customer && customer.name)
end
