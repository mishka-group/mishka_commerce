# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Roles do
  @moduledoc """
  The "Who can do what" card of the Settings page: the ready sets of permissions, how many people of the store have
  each, and a drawer with what each may do. People are given permissions on the CMS's own page of users, which the card
  and the drawer link to for who may open it.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  import MishkaCmsCore.Helpers, only: [path: 2]

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Store.Helpers.Team
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias Phoenix.LiveView.JS

  @impl true
  def mount(socket), do: {:ok, assign(socket, :open, nil)}

  @impl true
  def update(%{heard: _message}, socket), do: {:ok, socket}

  def update(%{context: %{site_id: site_id, actor: actor}} = assigns, socket) do
    new_socket =
      socket
      |> assign(assigns)
      |> assign_new(:counts, fn -> Team.counts(site_id) end)
      |> assign_new(:users?, fn ->
        Settings.permitted?(%{permission: ["admin:dashboard:user"]}, actor)
      end)

    {:ok, new_socket}
  end

  @impl true
  def handle_event("role", %{"role" => name}, socket),
    do: {:noreply, assign(socket, :open, Enum.find(roles(), &(to_string(&1.role) == name)))}

  def handle_event("close", _params, socket), do: {:noreply, assign(socket, :open, nil)}

  defp roles do
    [
      %{
        role: :owner,
        icon: "key",
        title: gettext("Owner"),
        sub: gettext("Everything of the shop"),
        can: []
      }
      | for {role, names} <- Permissions.roles() do
          Map.merge(words(role), %{role: role, can: can(names)})
        end
    ]
  end

  defp words(:shop_manager),
    do: %{
      icon: "user",
      title: gettext("Shop manager"),
      sub: gettext("Products, orders, discounts, settings")
    }

  defp words(:packer),
    do: %{icon: "box", title: gettext("Packer"), sub: gettext("Orders, stock and parcels")}

  defp words(:support),
    do: %{
      icon: "chat",
      title: gettext("Support"),
      sub: gettext("Orders, buyers and returns, no settings")
    }

  defp words(:bookkeeper),
    do: %{
      icon: "receipt",
      title: gettext("Bookkeeper"),
      sub: gettext("Payments, payouts and tax, no products")
    }

  defp can(names) do
    for area <- Permissions.areas(), List.first(Permissions.names(area)) in names, do: area(area)
  end

  defp area(:catalogue), do: gettext("Products, their variants and collections")
  defp area(:stock), do: gettext("Stock, its places and its moves")
  defp area(:order), do: gettext("Orders and carts with the buyer's address, and the overview")
  defp area(:order_move), do: gettext("Bring an order along its steps, hold it and release it")

  defp area(:order_place),
    do: gettext("Make an order by hand, also with a customer's store credit")

  defp area(:order_cancel), do: gettext("Cancel an order")
  defp area(:refund), do: gettext("Give money back to a buyer")
  defp area(:delivery), do: gettext("Packing, labels, shipments and delivery rates")
  defp area(:return), do: gettext("Returns buyers ask for")
  defp area(:customer), do: gettext("Buyers, their addresses, notes and store credit")
  defp area(:discount), do: gettext("Discounts and codes")
  defp area(:payment), do: gettext("Ways to pay, their keys, and tax")
  defp area(:payout), do: gettext("Money on its way to the store's bank")

  defp area(:storefront),
    do: gettext("What visitors see: the shop's pages, languages, search and emails")

  defp area(:settings), do: gettext("The store's details and rules")
  defp area(:extend), do: gettext("Plugins, order flow, rules and custom fields")
  defp area(:developer), do: gettext("API keys and webhooks")
  defp area(:store), do: gettext("The stores of this install: make, pause and close one")
  defp area(:plan), do: gettext("The plan and what it counts")
  defp area(:erase), do: gettext("Erase a buyer's personal data for good")

  @impl true
  def render(assigns) do
    ~H"""
    <section id={@id} class={[Components.surface(), "p-5"]} data-testid="commerce-settings-roles">
      <Components.card_head
        title={gettext("Who can do what")}
        sub={
          gettext("People and roles are those of the CMS. Commerce adds its own permissions to them.")
        }
        class="items-start!"
      >
        <Components.action_button
          :if={@users?}
          variant={:small}
          navigate={path(@socket, "/admin/dashboard/account/users")}
          data-testid="commerce-settings-roles-users"
        >
          {gettext("Users of the CMS")}
        </Components.action_button>
      </Components.card_head>
      <div class="mt-3 flex flex-col gap-2">
        <button
          :for={role <- roles()}
          id={"#{@id}-#{role.role}"}
          type="button"
          aria-haspopup="dialog"
          phx-click="role"
          phx-target={@myself}
          phx-value-role={role.role}
          class="flex w-full cursor-pointer items-center gap-[11px] rounded-xl border border-[#ecebe6] bg-white px-3 py-2.5 text-start transition-colors hover:border-[#dcdad3] hover:bg-[#faf9f6] focus-visible:outline-2 focus-visible:outline-[#5b57d6]"
          data-testid={"commerce-settings-role-#{role.role}"}
        >
          <Components.tile icon={role.icon} size={32} />
          <span class="min-w-0 flex-1">
            <span class="block text-[12.5px] font-bold text-[#17161a]">{role.title}</span>
            <span class="block text-[11px] font-medium text-[#6f6d68]">{role.sub}</span>
          </span>
          <span class="text-[11.5px] font-semibold text-[#6f6d68]">
            {people(@counts[role.role])}
          </span>
          <Components.glyph
            name="chevr"
            size={14}
            stroke="2"
            class="text-[#8b887f] rtl:rotate-180"
          />
        </button>
        <p
          :if={@counts.others > 0}
          class="m-0 text-[11.5px] font-medium text-[#6f6d68]"
          data-testid="commerce-settings-role-others"
        >
          {others(@counts.others)}
        </p>
      </div>
      <UIAdapter.drawer
        :if={@open}
        id={@id <> "-drawer"}
        show
        return_focus={"##{@id}-#{@open.role}"}
        on_close={JS.push("close", target: @myself)}
        title={@open.title}
        sub={@open.sub}
        icon={@open.icon}
        chips={[{:mute, people(@counts[@open.role])}, {:info, gettext("Set of permissions")}]}
      >
        <div data-testid="commerce-settings-role-can">
          <h3 class="m-0 mb-2 text-xs font-bold text-[#17161a]">{gettext("Can")}</h3>
          <ul class="m-0 list-none rounded-xl border border-[#ecebe6] p-0">
            <li
              :for={can <- can_words(@open)}
              class="flex items-center gap-2.5 border-b border-[#f0efea] px-3.5 py-2.5 text-[12.5px] font-medium text-[#3a382f] last:border-b-0"
            >
              <Components.glyph name="check" size={14} stroke="2" class="text-[#177a53]" />
              <span class="min-w-0 flex-1">{can}</span>
            </li>
          </ul>
          <p class="mt-3.5 mb-0 text-xs leading-normal font-medium text-[#6f6d68]">
            {gettext(
              "Who has which permission is changed in the CMS, where those of Commerce are listed beside its own."
            )}
          </p>
        </div>
        <:footer :if={@users?}>
          <Components.action_button
            variant={:primary}
            navigate={path(@socket, "/admin/dashboard/account/users")}
            data-testid="commerce-settings-role-users"
          >
            {gettext("Users of the CMS")}
          </Components.action_button>
        </:footer>
      </UIAdapter.drawer>
    </section>
    """
  end

  defp can_words(%{can: []}), do: [gettext("All of Commerce, with payouts and closing the store")]
  defp can_words(%{can: can}), do: can

  defp people(0), do: gettext("nobody")

  defp people(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} person}}\n* {{{$count} people}}",
      count: count
    )
  end

  defp others(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{One more person has some of these permissions.}}\n* {{{$count} more people have some of these permissions.}}",
      count: count
    )
  end
end
