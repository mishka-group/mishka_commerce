# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.StorePick do
  @moduledoc """
  "These settings belong to one store": the card a page that works on one store shows a master who looks at
  All stores (`MishkaCommerce.Store.StorePick`). A page draws it while it has no store, and keeps the pick:

      <StorePick.card :if={!@site_id} id="commerce-tax-store-pick" current_user={@current_user} />

      def handle_info({:store_picked, site_id}, socket),
        do: {:noreply, StorePick.keep(socket, site_id, "/admin/dashboard/commerce/tax")}
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Toast

  attr(:id, :string, required: true, doc: "also its `data-testid`; the form in it is `<id>-form`")
  attr(:current_user, :any, required: true)

  @doc "The name of the store a person looks at, and nothing on All stores."
  @spec name(String.t() | nil) :: String.t() | nil
  def name(nil), do: nil

  def name(site_id) when is_binary(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{name: name}} -> name
      {:error, :not_found} -> gettext("this store")
    end
  end

  @doc "The card with the picker. A pick reaches the page as `{:store_picked, site_id}`."
  def card(assigns) do
    ~H"""
    <section
      id={@id}
      data-testid={@id}
      class="flex max-w-[720px] flex-wrap items-start gap-3 rounded-[16px] border border-[#dcdaf7] bg-[#faf9ff] p-4"
    >
      <span class="grid size-[30px] flex-none place-items-center rounded-[9px] bg-[#f2f1fc] text-[#4f4bcc]">
        <UIAdapter.glyph name="store" size={15} />
      </span>
      <div class="min-w-0 flex-[1_1_240px]">
        <h2 class="m-0 text-[13px] leading-[1.45] font-bold text-[#17161a]">
          {gettext("These settings belong to one store")}
        </h2>
        <p class="m-0 mt-0.5 text-[12px] leading-[1.45] font-medium text-[#6f6d68]">
          {gettext("You see all stores as a master. Pick the store to look at and change.")}
        </p>
      </div>
      <div class="w-full min-w-0 sm:w-[260px]">
        <.live_component
          module={MishkaGervaz.Form.Web.Live}
          id={@id <> "-form"}
          resource={MishkaCommerce.Store.StorePick}
          current_user={@current_user}
          submit={:external}
        />
      </div>
    </section>
    """
  end

  @doc """
  Keeps `site_id` as the store the master looks at on every admin page and opens `to` again for it. A store
  they may not open is said in a toast.
  """
  @spec keep(Phoenix.LiveView.Socket.t(), String.t(), String.t()) :: Phoenix.LiveView.Socket.t()
  def keep(%{assigns: %{current_user: master}} = socket, site_id, to) do
    case AdminSite.keep(master, site_id) do
      :ok ->
        Phoenix.LiveView.push_navigate(socket, to: path(socket, to))

      {:error, :refused} ->
        Toast.push(socket, :error, gettext("That store cannot be opened."))
    end
  end
end
