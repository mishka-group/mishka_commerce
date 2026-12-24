# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Form do
  @moduledoc """
  What a buyer types at the checkout, made plain on its way in and looked at before the money is asked for.

  All of it is kept as it was typed, also what is wrong, so going back and forth loses nothing. `wrong/3` says what is wrong with it, a sentence a
  field: while they type only of what is written, and once they press to pay of what lacks too.
  """

  alias MishkaCommerce.Carts.{Cart, Places, Who, Words}
  alias MishkaCommerce.Settings

  @yes ["true", "on", "yes"]

  @doc "What the store asks a buyer: `commerce.checkout.guest`, `phone`, `note`, `terms` and `newsletter`."
  @spec rules(String.t()) :: %{atom() => boolean()}
  def rules(site_id) do
    Map.new([:guest, :phone, :note, :terms, :newsletter], fn rule ->
      {rule, Settings.get("commerce.checkout.#{rule}", site_id) == true}
    end)
  end

  @doc """
  The cart with what the shop knows without asking where the buyer wrote nothing: the email and the address of who is signed in, and else the
  country of the store.
  """
  @spec filled(Cart.t(), Who.t()) :: Cart.t()
  def filled(%{email: email, ship_to: place} = cart, who) do
    known = if place == nil, do: Places.known(who.customer) || Places.of_pickup(who.site_id, nil)
    %{cart | email: email || own_email(who), ship_to: place || known}
  end

  defp own_email(%{user: %{email: email}}), do: to_string(email)
  defp own_email(_guest), do: nil

  @doc "What of `typed` belongs on the cart, for the contact, the note and what the buyer agrees to. `news` are the words beside the box of the news."
  @spec contact(map(), Cart.t(), String.t() | nil) :: map()
  def contact(typed, cart, news) do
    texts =
      for {text, name, longest} <- [
            {"email", :email, 320},
            {"phone", :phone, 40},
            {"note", :note, 1_000}
          ],
          is_binary(typed[text]),
          into: %{},
          do: {name, cleaned(typed[text], name, longest)}

    texts
    |> agreed(typed, "newsletter", :agreed_to, cart.agreed_to || news)
    |> agreed(typed, "terms", :terms_at, cart.terms_at || DateTime.utc_now())
  end

  defp cleaned(text, name, longest) do
    said = if name == :note, do: lines(text, longest), else: Words.typed(text, longest)
    if said != "", do: said
  end

  defp lines(text, longest) do
    text
    |> String.replace_invalid("")
    |> String.split(["\r\n", "\n"])
    |> Enum.map_join("\n", &Words.typed(&1, longest))
    |> String.trim()
    |> String.slice(0, longest)
  end

  defp agreed(changes, typed, text, name, yes) do
    case typed do
      %{^text => said} -> Map.put(changes, name, if(said in @yes, do: yes))
      _not_asked -> changes
    end
  end

  @doc "What is wrong with what the cart holds, by the name of its field. `kind` is what an address is for, or `:none` when none is asked."
  @spec wrong(Cart.t(), %{atom() => boolean()}, :parcel | :tax | :none, :typed | :all) :: %{
          atom() => String.t()
        }
  def wrong(cart, rules, kind, how) do
    %{}
    |> email(cart.email, how)
    |> phone(cart.phone, rules.phone, how)
    |> terms(cart.terms_at, rules.terms, how)
    |> Map.merge(if(kind == :none, do: %{}, else: Places.wrong(Places.written(cart), kind, how)))
  end

  defp email(wrong, nil, :all), do: Map.put(wrong, :email, Words.said(:needed))
  defp email(wrong, nil, :typed), do: wrong

  defp email(wrong, email, _how) do
    if email =~ ~r/^[^\s@,;<>"]+@[^\s@,;<>"]+\.[^\s@,;<>".]{2,}$/u,
      do: wrong,
      else: Map.put(wrong, :email, Words.said(:check_email))
  end

  defp phone(wrong, _phone, false, _how), do: wrong
  defp phone(wrong, nil, true, :all), do: Map.put(wrong, :phone, Words.said(:needed))
  defp phone(wrong, nil, true, :typed), do: wrong

  defp phone(wrong, phone, true, _how) do
    digits = String.replace(phone, ~r/\D/, "")

    if phone =~ ~r/^[+0-9 ()\/.\-]+$/ and String.length(digits) in 6..15,
      do: wrong,
      else: Map.put(wrong, :phone, Words.said(:check_phone))
  end

  defp terms(wrong, nil, true, :all), do: Map.put(wrong, :terms, Words.said(:accept))
  defp terms(wrong, _accepted_or_not_asked, _rule, _how), do: wrong
end
