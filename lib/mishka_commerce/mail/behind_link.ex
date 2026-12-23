# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.BehindLink do
  @moduledoc """
  What is behind a link of an email, by the key in it. A key opens one thing of one store: the order of a letter as it stands, with no
  address and no name. An order whose buyer was erased, a letter that is gone and a key of another store are all `:error`.
  """

  require Ash.Query

  alias MishkaCommerce.Mail.{Amounts, Letter, Links, Writer}
  alias MishkaCommerce.Orders.Helpers.Path
  alias MishkaCommerce.Orders.Paying

  @doc "The letter of a key with its order."
  @spec order(String.t(), String.t()) :: {:ok, struct(), struct()} | :error
  def order(key, site_id) when is_binary(key) and byte_size(key) <= 80 do
    with %{order_id: "" <> id} = letter <- letter(key, site_id),
         {:ok, order} <-
           MishkaCommerce.get_order(id, tenant: site_id, authorize?: false, load: [:lines]) do
      {:ok, letter, order}
    else
      _none -> :error
    end
  end

  def order(_key, _site_id), do: :error

  defp letter(key, site_id) do
    Letter
    |> Ash.Query.filter(key == ^key)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  @doc "What the page of an order shows: the lines and the amounts of a confirmation, and what is still to pay."
  @spec told(struct(), struct()) :: %{lines: [map()], rows: [map()]}
  def told(%{language: language, site_id: site_id}, order) do
    kind = %{key: if(Amounts.given_back?(order), do: "refund", else: place(order)), items: true}
    about = %{order: order, site_id: site_id}

    Writer.speaking(language, site_id, fn ->
      %{lines: Writer.lines(kind, about), rows: Writer.rows(kind, about)}
    end)
  end

  defp place(order) do
    cond do
      owed?(order) -> "wait"
      Path.pickup?(order) -> "pickready"
      true -> "confirm"
    end
  end

  @doc "Where an order is by now, in one sentence, or nil while it waits for its money."
  @spec where(struct()) :: String.t() | nil
  def where(%{state: :ended}), do: Writer.said("This order was cancelled.")
  def where(%{stage: :delivered}), do: Writer.said("It has arrived.")
  def where(%{stage: :shipped}), do: Writer.said("It is on its way.")

  def where(%{stage: :packed} = order),
    do: if(Path.pickup?(order), do: Writer.said("It is ready to be picked up."), else: packing())

  def where(order), do: if(Path.cleared?(order), do: packing())

  defp packing, do: Writer.said("We are packing it.")

  @doc "Whether something of the order is still to be paid by its buyer."
  @spec owed?(struct()) :: boolean()
  def owed?(%{state: :ended}), do: false
  def owed?(%{payment_state: state}) when state in [:held, :on_delivery], do: false
  def owed?(order), do: Path.missing(order) > 0

  @doc "The ways the buyer can pay what is owed on a page of a provider."
  @spec ways(struct()) :: [struct()]
  def ways(order), do: if(owed?(order), do: Paying.ways(order, :link), else: [])

  @doc "The page of the provider where it is paid, by one of `ways/1`."
  @spec pay(struct(), struct(), String.t()) :: {:ok, String.t()} | :error
  def pay(%{key: key, site_id: site_id}, order, way) do
    with true <- Enum.any?(ways(order), &(&1.key == way)),
         {:ok, %{url: "https://" <> _host = url}} <-
           Paying.link(order, way, Links.order(key, site_id)) do
      {:ok, url}
    else
      _none -> :error
    end
  end
end
