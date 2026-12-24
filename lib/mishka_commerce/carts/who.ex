# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Who do
  @moduledoc """
  Who presses, and how they read the shop: whose cart it is. It is made of what the server knows and never of what a browser sent.

      Who.of(site_id, socket.assigns)
      Who.of_conn(conn, "ja")

  A person who is signed in has the cart of their account, anybody else that of the key in their session. With neither, as in the page
  builder and a preview, there is no `Who` and no cart.
  """

  use GuardedStruct

  require Ash.Query

  alias MishkaCmsCore.Runtime.VisitorKey
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Storefront
  alias MishkaCommerce.Storefront.Visitor

  guardedstruct do
    field :site_id, String.t(), enforce: true
    field :visitor, struct(), enforce: true, doc: "`MishkaCommerce.Storefront.Visitor`."
    field :key, String.t(), doc: "The hash of the key of their session."
    field :user, struct(), doc: "Who is signed in."
    field :customer, struct(), doc: "The customer of who is signed in, once `known/1` read it."
    field :address, String.t(), doc: "Where they connect from, for the limits of a network."
  end

  @doc "Who looks at a page, by the assigns the CMS hands a block, or nil with nobody there or on a site that is no store."
  @spec of(String.t(), map()) :: t() | nil
  def of(site_id, assigns) do
    made(
      Storefront.visitor(site_id, assigns),
      assigns[:visitor_key],
      assigns[:current_user],
      address(assigns[:client_request])
    )
  end

  defp address(%{remote_ip: "" <> address}), do: address
  defp address(_unknown), do: nil

  @doc "Who sent a request to an endpoint of the shop, who reads in `language`."
  @spec of_conn(Plug.Conn.t(), String.t() | nil) :: t() | nil
  def of_conn(%{assigns: %{current_site: %{id: site_id}} = assigns} = conn, language) do
    user = assigns[:current_user]

    site_id
    |> Visitor.of(language, actor: user)
    |> made(VisitorKey.of(conn), user, conn.remote_ip |> :inet.ntoa() |> to_string())
  end

  def of_conn(_no_site, _language), do: nil

  defp made(nil, _key, _user, _address), do: nil
  defp made(_visitor, nil, nil, _address), do: nil

  defp made(%{site_id: site_id} = visitor, key, user, address) do
    struct!(__MODULE__,
      site_id: site_id,
      visitor: visitor,
      key: key && VisitorKey.hash(key),
      user: user,
      address: address
    )
  end

  @doc "The same with the customer of the account, in one query. A guest is nobody the shop knows, whatever email they type."
  @spec known(t()) :: t()
  def known(%__MODULE__{user: %{id: id}, site_id: site_id, customer: nil} = who) do
    customer =
      Customer
      |> Ash.Query.filter(user_id == ^id and is_nil(erased_at) and is_nil(merged_into_id))
      |> Ash.read_one!(tenant: site_id, authorize?: false)

    %{who | customer: customer}
  end

  def known(who), do: who

  @doc "What stays the same for one person of a store, for a count of what they do. It names nobody."
  @spec name(t()) :: String.t()
  def name(%__MODULE__{user: %{id: id}}), do: "account:" <> id
  def name(%__MODULE__{key: key}), do: "visitor:" <> key

  @doc "The same of the assigns of a page, nil with nobody there."
  @spec name(struct() | nil, struct() | nil) :: String.t() | nil
  def name(%{id: id}, _key), do: "account:" <> id
  def name(nil, %VisitorKey{} = key), do: "visitor:" <> VisitorKey.hash(key)
  def name(_nobody, _no_key), do: nil
end
