# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Carts.One do
  @moduledoc "One left cart in words (`MishkaCommerceWeb.Live.Admin.Dashboard.Cart.Index`): its steps, its shelf, why its buyer may have left and what happened."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Amount
  alias MishkaCommerceWeb.Parts.Carts.List

  @stages [:cart, :contact, :delivery, :payment]

  @doc "The head: whose cart it is."
  @spec title(map()) :: String.t()
  def title(cart) do
    case called(cart) do
      nil -> gettext("Cart of a visitor")
      name -> gettext("Cart of {$buyer}", buyer: name)
    end
  end

  @doc "The name of the buyer, else the email, else nothing."
  @spec called(map()) :: String.t() | nil
  def called(%{name: "" <> name}) when name != "", do: name
  def called(%{email: "" <> email}) when email != "", do: email
  def called(_nobody), do: nil

  @doc "The four steps to an order, each `:done`, `:stopped` or `:ahead`."
  @spec steps(map()) :: [map()]
  def steps(%{stage: stage, won_at: won_at} = cart) do
    stopped = Enum.find_index(@stages, &(&1 == stage))

    for {step, index} <- Enum.with_index(@stages) do
      state =
        cond do
          won_at != nil or index < stopped -> :done
          index == stopped -> :stopped
          true -> :ahead
        end

      %{step: step, label: List.stage_words(step), state: state, note: note(step, state, cart)}
    end
  end

  defp note(:cart, _state, %{lines: lines}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} line}}\n* {{{$count} lines}}",
      count: length(lines)
    )
  end

  defp note(:contact, _state, %{email: "" <> email}) when email != "", do: email
  defp note(:contact, :ahead, _cart), do: gettext("not reached")
  defp note(:contact, _state, _cart), do: gettext("no email given")
  defp note(:payment, :done, _cart), do: gettext("paid")
  defp note(:payment, :stopped, _cart), do: gettext("opened, not paid")
  defp note(_step, :ahead, _cart), do: gettext("not reached")
  defp note(_step, :stopped, _cart), do: gettext("stopped here")
  defp note(_step, :done, _cart), do: gettext("done")

  @doc "The chip of a line: its tone and its words."
  @spec shelf(map()) :: {atom(), String.t()}
  def shelf(%{shelf: :there}), do: {:ok, gettext("in stock")}
  def shelf(%{shelf: :gone}), do: {:bad, gettext("not sold any more")}
  def shelf(%{shelf: :refused, trouble: why}), do: {:bad, why}
  def shelf(%{shelf: {:short, 0}}), do: {:bad, gettext("sold out now")}

  def shelf(%{shelf: {:short, left}}),
    do:
      {:bad,
       gettext(
         ".input {$count :number}\n.match $count\none {{only {$count} left}}\n* {{only {$count} left}}",
         count: left
       )}

  def shelf(%{shelf: {:few, left}}),
    do:
      {:warn,
       gettext(
         ".input {$count :number}\n.match $count\none {{{$count} left}}\n* {{{$count} left}}",
         count: left
       )}

  @doc "Why the buyer may have left: an icon, what was seen, and what to make of it."
  @spec why(term()) :: map()
  def why({:code, code}) do
    %{
      icon: "tag",
      title: gettext("Typed the code {$code}, and it did not work", code: code),
      text:
        gettext("No discount of the store has this code. A code that works may bring them back.")
    }
  end

  def why({:short, name}) do
    %{
      icon: "box",
      title: gettext("{$product} is short now", product: name),
      text:
        gettext("There is less on the shelf than the cart holds. Fix the stock before you write.")
    }
  end

  def why({:gone, name}) do
    %{
      icon: "box",
      title: gettext("{$product} is not sold any more", product: name),
      text: gettext("It leaves the cart as the buyer comes back.")
    }
  end

  def why({:delivery, price}) do
    %{
      icon: "truck",
      title: gettext("Saw what the delivery costs"),
      text:
        gettext("At home it starts at {$price}. Free delivery from an amount helps most here.",
          price: Amount.words(price)
        )
    }
  end

  def why(:payment) do
    %{
      icon: "card",
      title: gettext("Stopped at the payment"),
      text: gettext("The address was typed, and they did not pay.")
    }
  end

  def why(:looked) do
    %{
      icon: "eye",
      title: gettext("Looked and left"),
      text: gettext("They never started the checkout.")
    }
  end

  @doc "What happened, the newest first."
  @spec happened(map()) :: [map()]
  def happened(%{reminders: reminders, left_at: left_at, won_at: won_at} = cart) do
    [
      won_at &&
        %{at: won_at, icon: "check", tone: :ok, title: gettext("Came back, and it is an order")},
      left_at &&
        %{
          at: left_at,
          icon: "clock",
          tone: :warn,
          title: gettext("Left the shop. Stopped at: {$step}", step: List.stage_words(cart.stage))
        },
      %{
        at: cart.inserted_at,
        icon: "cart",
        tone: :mute,
        title: gettext("Put the first thing in the cart")
      }
    ]
    |> Enum.filter(& &1)
    |> Enum.concat(Enum.flat_map(reminders, &reminded/1))
    |> Enum.sort_by(& &1.at, {:desc, DateTime})
  end

  defp reminded(%{opened_at: opened_at} = reminder) do
    sent = %{at: reminder.inserted_at, icon: "mail", tone: :info, title: sent(reminder)}

    if opened_at,
      do: [
        %{
          at: opened_at,
          icon: "eye",
          tone: :ok,
          title: gettext("Followed the link of a reminder")
        },
        sent
      ],
      else: [sent]
  end

  defp sent(%{by: :rule, code: nil}), do: gettext("A reminder went by itself")
  defp sent(%{by: :person, code: nil}), do: gettext("A person of the store sent a reminder")

  defp sent(%{by: :rule, code: code}),
    do: gettext("A reminder went by itself, with the code {$code}", code: code)

  defp sent(%{by: :person, code: code}),
    do: gettext("A person of the store sent the code {$code} with the cart", code: code)

  @doc "One line of advice."
  @spec advice(atom()) :: String.t()
  def advice(:open),
    do: gettext("No reminder went out yet. One soon after they left helps the most.")

  def advice(:reminded),
    do: gettext("A reminder went out. A second one with a code is the usual next step.")

  def advice(:won), do: gettext("This cart was won back already.")
  def advice(:no_email), do: gettext("This visitor gave no email. Nothing can be sent.")
  def advice(:no_yes), do: gettext("This buyer did not say yes to emails like this.")
end
