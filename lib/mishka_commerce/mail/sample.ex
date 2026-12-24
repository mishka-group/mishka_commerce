# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Sample do
  @moduledoc """
  What stands in an email nobody bought anything for: the preview of the page Emails and the email a seller sends to themself. It is made
  of the products a visitor sees, at the price they see, and of a name nobody has. It never has anything of a buyer or an order.
  """

  alias MishkaCommerce.Amount
  alias MishkaCommerce.Mail.{Goods, Kind, Links, Words, Writer}
  alias MishkaCommerce.Orders.Unpaid
  alias MishkaCommerce.Store.Helpers.Rates

  @name "Mara"

  @doc "What the sample email `kind` is about, for `MishkaCommerce.Mail.Writer.sheet/4`."
  @spec about(Kind.t(), String.t(), String.t()) :: Writer.about()
  def about(kind, language, site_id) do
    shop = Links.shop(language, site_id)

    %{
      site_id: site_id,
      language: language,
      name: @name,
      bought: Words.speaking(language, site_id, fn -> of(kind, bought(language, site_id)) end),
      words: %{},
      days: Unpaid.days(site_id),
      link: shop,
      stop: if(Kind.stoppable?(kind), do: %{href: shop, at_once: shop}),
      sample: true
    }
  end

  defp of(%{group: "carts"}, %{rows: [_number | rows]} = bought), do: %{bought | rows: rows}
  defp of(_kind, bought), do: bought

  defp bought(language, site_id) do
    case Rates.of(site_id) do
      nil -> %{lines: [], rows: []}
      %{base: currency} -> language |> Goods.newest(site_id) |> sold(site_id, currency)
    end
  end

  defp sold(nil, site_id, currency),
    do: %{lines: [], rows: rows(currency |> Amount.of(0) |> Amount.words(), site_id)}

  defp sold(%{name: name, look: look, photo: photo, price: price}, site_id, _currency) do
    line = %{
      name: name,
      quantity: MishkaCmsCore.Localized.number(1),
      amount: price.charged || price.now,
      color: (look && look.color) || "#e7e5de"
    }

    line =
      case picture(photo, look, site_id) do
        nil -> line
        address -> Map.put(line, :photo, address)
      end

    %{lines: [line], rows: rows(line.amount, site_id)}
  end

  defp picture(%{picture: %{relative_path: path}}, _look, site_id),
    do: Writer.photo(path, site_id)

  defp picture(_none, %{photo: path}, site_id), do: Writer.photo(path, site_id)
  defp picture(_none, _look, _site_id), do: nil

  defp rows(total, site_id) do
    %{order_prefix: prefix} = MishkaCommerce.store_profile!(tenant: site_id, authorize?: false)
    [Writer.row(:order_number, "#{prefix}-1001"), Writer.row(:total, total, true)]
  end
end
