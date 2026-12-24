# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail do
  @moduledoc """
  The emails of a store to its buyers. Whoever knows that something happened says it here, and the email goes, once, in the language of
  its reader, when the store has it on:

      Mail.post(site_id, "retok", %{once: return.id, order_id: return.order_id, link: label_url})

  Call it in the transaction of what happened: the letter is written with it or not at all, and its job sends it afterwards. The moments
  of an order, a payment and the stock are known already (`MishkaCommerce.Mail.Moments`).

  | What | Where |
  |---|---|
  | which emails there are | `MishkaCommerce.Mail.Kind`, `MishkaCommerce.Plugin.Email` |
  | their words and switches in a store | `MishkaCommerce.Mail.Templates` |
  | each one that was sent | `MishkaCommerce.Mail.Letter` |
  | how it is written and laid out | `MishkaCommerce.Mail.Writer`, `Html`, `Plain` |
  """

  require Ash.Query

  alias MishkaCommerce.Buyers.{Customer, Helpers}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Mail.{Facts, Heard, Kind, Letter, Templates}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Plugin.EmailChannel
  alias MishkaCommerce.Plugins
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @doc """
  Has the email `email` sent for the store, once for each `once` of `facts` (`MishkaCommerce.Mail.Facts`). `{:ok, :off}` when the store
  does not send it, and the letter that is there already when it was asked before.
  """
  @spec post(String.t(), String.t(), map()) :: {:ok, Letter.t() | :off} | {:error, term()}
  def post(site_id, email, facts) when is_binary(site_id) do
    with {:ok, facts} <- Facts.builder(facts),
         {:ok, kind} <- known(email, site_id) do
      if facts.by_hand or Templates.on?(kind, Templates.of(email, site_id)),
        do: facts |> about(site_id) |> written(email, site_id),
        else: {:ok, :off}
    end
  end

  defp known(email, site_id) do
    case Kind.fetch(email, site_id) do
      {:ok, kind} ->
        {:ok, kind}

      :error ->
        if email in Enum.map(Kind.own(), & &1.key),
          do: {:ok, %{on: false}},
          else: {:error, :unknown_email}
    end
  end

  defp written(facts, email, site_id) do
    ways = Enum.map(EmailChannel |> Plugins.all(site_id), & &1.info().key)

    Enum.reduce_while(ways ++ ["email"], {:ok, nil}, fn way, _before ->
      case write(Map.merge(facts, %{email: email, channel: way}), site_id) do
        {:ok, letter} -> {:cont, {:ok, letter}}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp write(fields, site_id) do
    Letter
    |> Ash.Changeset.for_create(:system_post, fields, tenant: site_id, authorize?: false)
    |> Ash.create(return_skipped_upsert?: true)
  end

  defp about(facts, site_id) do
    given = facts |> Map.from_struct() |> Map.reject(fn {_field, value} -> value in [nil, ""] end)

    site_id
    |> whose(facts)
    |> Map.merge(given)
    |> in_test()
    |> Map.put_new_lazy(:language, fn -> site_id |> ShopLanguages.shown() |> hd() end)
  end

  defp whose(site_id, %{order_id: "" <> id}) do
    case Ash.get(Order, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      {:ok, %{} = order} ->
        there(%{
          to: order.email,
          name: order.customer_name || Shapes.at(order.ship_to, :name),
          phone: Shapes.at(order.ship_to, :phone),
          language: order.language,
          customer_id: order.customer_id,
          test: order.test
        })

      _gone ->
        %{}
    end
  end

  defp whose(site_id, %{customer_id: "" <> id}) do
    case Ash.get(Customer, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      {:ok, %{} = customer} ->
        there(%{
          to: customer.email,
          name: customer.name,
          phone: customer.phone,
          language: customer.language
        })

      _gone ->
        %{}
    end
  end

  defp whose(_site_id, _facts), do: %{}

  defp there(fields), do: Map.reject(fields, fn {_field, value} -> value in [nil, ""] end)

  defp in_test(%{test: true} = fields), do: Map.drop(fields, [:to, :name, :phone])
  defp in_test(fields), do: fields

  @doc """
  What a provider heard later of an email, for the plugin that listens to it: `:bounced`, `:opened` or `:complained`, by the id the
  provider gave it. A complaint stops every advert to the address.
  """
  @spec heard(String.t(), String.t(), :bounced | :opened | :complained) :: :ok | :unknown
  def heard(site_id, message_id, what)
      when is_binary(site_id) and is_binary(message_id) and
             what in [:bounced, :opened, :complained],
      do: Heard.of_provider(site_id, message_id, what)

  @doc "Forgets every letter to an address, as its owner is erased from the store."
  @spec forget(String.Chars.t(), String.t()) :: :ok
  def forget(email, site_id) do
    address = Helpers.email(email)

    Letter
    |> Ash.Query.filter(to == ^address)
    |> Ash.bulk_destroy!(:system_forget, %{},
      strategy: [:atomic, :stream],
      tenant: site_id,
      authorize?: false
    )

    :ok
  end
end
