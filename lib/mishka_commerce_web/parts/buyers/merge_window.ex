# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Buyers.MergeWindow do
  @moduledoc """
  The window that merges two customers, for the list and for One customer.

      socket |> MergeWindow.attach()

      <MergeWindow.window merge={@buyers_merge} />

  The list opens it with both (`both/4`), One customer with the one of the page (`about/3`) and a button that
  runs `FormWindow.open(MergeWindow.id())`; the second is then picked in the form. The page hears the form's
  `{:form_saved, :create, %MishkaCommerce.Buyers.MergeForm{kept_id: id}}`.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.LiveView, only: [attach_hook: 4]

  alias MishkaCommerce.Buyers.{Helpers, Merge, MergeForm}
  alias MishkaCommerceWeb.Shared.FormWindow

  @window "commerce-customer-merge"

  @doc "The id of the window."
  @spec id() :: String.t()
  def id, do: @window

  @doc "Makes the page follow who is picked in the form."
  @spec attach(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def attach(socket) do
    socket
    |> assign(:buyers_merge, nil)
    |> attach_hook(:commerce_buyers_merge, :handle_info, &heard/2)
  end

  @doc "The window is about `customer`, and asks who the other one is. `user` acts in the customer's store."
  @spec about(Phoenix.LiveView.Socket.t(), map(), map()) :: Phoenix.LiveView.Socket.t()
  def about(socket, customer, user) do
    defaults = %{ask: true, one_id: customer.id, one: person(customer, user), other: nil}
    assign(socket, :buyers_merge, %{user: user, defaults: defaults})
  end

  @doc "The window is about these two. The one with an account is the one who stays, unless changed."
  @spec both(Phoenix.LiveView.Socket.t(), map(), map(), map()) :: Phoenix.LiveView.Socket.t()
  def both(socket, one, other, user) do
    [one, other] = Enum.sort_by([one, other], & &1.has_account, :desc)

    defaults = %{
      one_id: one.id,
      one: person(one, user),
      other_id: other.id,
      other: person(other, user)
    }

    assign(socket, :buyers_merge, %{user: user, defaults: defaults})
  end

  @doc "What the form says of a customer."
  @spec person(map(), map()) :: map()
  def person(customer, user) do
    %{
      id: customer.id,
      name: customer.name,
      email: Helpers.readable(customer.email),
      account?: customer.has_account == true,
      moves: Merge.moves(customer, actor: user)
    }
  end

  defp heard({:buyers_merge_with, id}, %{assigns: %{buyers_merge: %{} = merge}} = socket) do
    %{user: user, defaults: defaults} = merge
    opts = [actor: user, tenant: user.site_id, load: [:has_account]]

    other =
      case MishkaCommerce.get_customer(id, opts) do
        {:ok, customer} -> person(customer, user)
        {:error, _nobody} -> nil
      end

    {:halt, assign(socket, :buyers_merge, %{merge | defaults: %{defaults | other: other}})}
  end

  defp heard({:buyers_merge_with, _id}, socket), do: {:halt, socket}
  defp heard(_message, socket), do: {:cont, socket}

  @doc "The window. Once on a page; nothing is drawn until the page said who it is about."
  attr(:merge, :map, required: true, doc: "the page's `@buyers_merge`")

  @spec window(map()) :: Phoenix.LiveView.Rendered.t()
  def window(assigns) do
    ~H"""
    <.live_component
      :if={@merge}
      module={FormWindow}
      id={id()}
      resource={MergeForm}
      current_user={@merge.user}
      title={gettext("Merge two customers")}
      sub={
        gettext(
          "One buyer is left, with everything of both. The other sign-in stops working. This cannot be taken back."
        )
      }
      icon="link"
      width={660}
      save={gettext("Merge")}
      saving={gettext("Merging…")}
      defaults={@merge.defaults}
    />
    """
  end
end
