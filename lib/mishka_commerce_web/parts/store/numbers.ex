# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Numbers do
  @moduledoc """
  The "Order numbers" card of the Settings page: the prefix, the next order's number and the last one given, and the
  window that changes the prefix (`MishkaCommerce.Store.NumbersForm`).
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Store.NumbersForm
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.Shared.FormWindow
  alias MishkaGervaz.Toast

  @window "commerce-settings-numbers"
  @first 1000

  @impl true
  def mount(socket), do: {:ok, assign(socket, window: @window, profile: nil)}

  @impl true
  def update(%{heard: {:commerce, "store", _moment, _about}}, socket), do: {:ok, read(socket)}

  def update(%{heard: {:form_saved, _mode, %NumbersForm{}}}, socket) do
    new_socket = read(socket)

    Toast.send_toast(
      :ok,
      gettext("The next order is {$number}.", number: next(new_socket.assigns.profile))
    )

    {:ok, new_socket}
  end

  def update(%{heard: _message}, socket), do: {:ok, socket}

  def update(assigns, socket) do
    new_socket = assign(socket, assigns)

    case new_socket.assigns.profile do
      nil -> {:ok, read(new_socket)}
      _read_already -> {:ok, new_socket}
    end
  end

  defp read(%{assigns: %{context: %{site_id: site_id, actor: actor}}} = socket) do
    profile =
      MishkaCommerce.store_profile!(tenant: site_id, actor: actor, not_found_error?: false)

    assign(socket, profile: profile)
  end

  defp next(%{order_prefix: prefix, last_order_number: last}), do: "#{prefix}-#{last + 1}"

  defp last(%{last_order_number: @first}), do: gettext("the first one")

  defp last(%{last_order_number: last}),
    do: gettext("the last one was number {$number}", number: Integer.to_string(last))

  @impl true
  def render(assigns) do
    ~H"""
    <section
      id={@id}
      class={[Components.surface(), "p-5"]}
      data-testid="commerce-settings-numbers-card"
      hidden={!@profile}
    >
      <div :if={@profile}>
        <Components.card_head
          title={gettext("Order numbers")}
          sub={gettext("One row of numbers for each store, with no gap.")}
          class="items-start!"
        >
          <UIAdapter.button
            look={:plain}
            icon="edit"
            label={gettext("Change")}
            phx-click={FormWindow.open(@window)}
            data-testid="commerce-settings-numbers-change"
          />
        </Components.card_head>
        <div class="mt-3.5 grid grid-cols-2 gap-3 max-[640px]:grid-cols-1">
          <.number
            key="prefix"
            label={gettext("Prefix")}
            value={@profile.order_prefix}
            note={gettext("before every number")}
          />
          <.number
            key="next"
            label={gettext("Next order")}
            value={next(@profile)}
            note={last(@profile)}
          />
        </div>
        <.live_component
          module={FormWindow}
          id={@window}
          resource={NumbersForm}
          record_id={@profile.id}
          current_user={@context.actor}
          title={gettext("Order numbers")}
          sub={
            gettext(
              "The next order of {$store} gets the new prefix. Older orders keep their number.",
              store: @context.site_name
            )
          }
          note={gettext("The number itself cannot be set back.")}
          icon="receipt"
          width={460}
        />
      </div>
    </section>
    """
  end

  attr(:key, :string, required: true)
  attr(:label, :string, required: true)
  attr(:value, :string, required: true)
  attr(:note, :string, required: true)

  defp number(assigns) do
    ~H"""
    <Components.block class="px-3.5 py-3" title={@label}>
      <div
        dir="ltr"
        class={["text-start text-base font-bold text-[#17161a]", Components.mono_font()]}
        data-testid={"commerce-settings-numbers-#{@key}"}
      >
        {@value}
      </div>
      <div class="mt-0.5 text-[11px] font-medium text-[#6f6d68]">{@note}</div>
    </Components.block>
    """
  end
end
