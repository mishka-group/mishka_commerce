# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Returns.ReturnMoves do
  @moduledoc """
  What the pages Returns and One return do to a return, as the person who pressed and in its own store, with the words of the toast.
  An Undo is `{:return_undo, action, id}`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Parts.Orders.OrderMoves
  alias MishkaCommerceWeb.Parts.Returns.ReturnWords
  alias MishkaCommerceWeb.Shared.Refusal
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.Socket

  @load [:lines, :credit_notes, :about_order, :late, :done_by, :replacement]

  @doc "Whether `user` may do this kind of thing (`MishkaCommerce.Permissions`)."
  @spec may?(map() | nil, atom()) :: boolean()
  defdelegate may?(user, what), to: OrderMoves

  @doc "The return `id` as `user` reads it, with what the page draws, or `:error`."
  @spec read(String.t(), map()) :: {:ok, struct()} | :error
  def read(id, %{site_id: site_id} = user) do
    read =
      if site_id,
        do: MishkaCommerce.get_return(id, actor: user, tenant: site_id, load: @load),
        else: MishkaCommerce.master_get_return(id, actor: user, load: @load)

    with {:error, _not_here} <- read, do: :error
  end

  @doc "Does one thing to a return."
  @spec act(atom(), struct(), map(), map()) :: {:ok, struct()} | {:error, String.t()}
  def act(action, %{site_id: site_id} = return, facts, user) do
    case run(action, return, facts, Reader.acting(user, site_id)) do
      {:ok, return} -> {:ok, return}
      {:error, "" <> sentence} -> {:error, sentence}
      {:error, error} -> {:error, Refusal.sentence(error)}
    end
  end

  defp run(:approve, return, facts, as), do: MishkaCommerce.approve_return(return, facts, as)
  defp run(:choose, return, facts, as), do: MishkaCommerce.choose_return(return, facts, as)
  defp run(:receive, return, facts, as), do: MishkaCommerce.receive_return(return, facts, as)

  defp run(:decline, return, %{why: why}, as),
    do: MishkaCommerce.decline_return(return, why, %{}, as)

  defp run(:take_back_approval, return, _facts, as),
    do: MishkaCommerce.take_back_return_approval(return, %{}, as)

  defp run(:not_received, return, _facts, as),
    do: MishkaCommerce.return_not_received(return, %{}, as)

  defp run(:settle, %{id: id}, _facts, as), do: MishkaCommerce.settle_return(id, as)

  defp run(:take_back_another, %{id: id}, _facts, as),
    do: MishkaCommerce.take_back_another(id, as)

  @doc "Does it, says it, and offers the Undo there is."
  @spec press(Socket.t(), atom(), struct(), map()) :: Socket.t()
  def press(%{assigns: %{current_user: user}} = socket, action, return, facts \\ %{}) do
    case act(action, return, facts, user) do
      {:ok, now} -> told(socket, action, now)
      {:error, sentence} -> Toast.push(socket, :warn, sentence, ms: 9_000)
    end
  end

  @doc "Says that it is done."
  @spec told(Socket.t(), atom(), struct()) :: Socket.t()
  def told(socket, action, now), do: Toast.push(socket, :ok, done(action, now), undo(action, now))

  @doc "What was done, for a toast."
  @spec done(atom(), struct()) :: String.t()
  def done(:approve, %{state: :received}),
    do: gettext("Approved. The buyer keeps it, so only the money is left.")

  def done(:approve, _return),
    do: gettext("Approved. The buyer gets an email how to send it back.")

  def done(:decline, _return), do: gettext("Declined. The buyer gets your reason by email.")
  def done(:choose, _return), do: gettext("Changed.")

  def done(:receive, %{restocked: true}), do: gettext("It came back, and it is for sale again.")
  def done(:receive, _written_off), do: gettext("It came back, and it does not go on the shelf.")

  def done(:settle, %{state: :settled} = return), do: ReturnWords.settled(return)
  def done(:settle, _on_its_way), do: gettext("The money is on its way.")
  def done(_undone, _return), do: gettext("Taken back.")

  defp undo(:approve, %{id: id}), do: [undo: {:return_undo, :take_back_approval, id}]
  defp undo(:receive, %{id: id}), do: [undo: {:return_undo, :not_received, id}]

  defp undo(:settle, %{id: id, state: :settled, wants: :another}),
    do: [undo: {:return_undo, :take_back_another, id}, ms: 9_000]

  defp undo(_final, _return), do: []

  @doc "What Undo does."
  @spec undone(Socket.t(), atom(), String.t()) :: Socket.t()
  def undone(%{assigns: %{current_user: user}} = socket, action, id) do
    case read(id, user) do
      {:ok, return} -> press(socket, action, return)
      :error -> socket
    end
  end
end
