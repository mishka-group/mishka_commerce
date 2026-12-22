# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Store.Rules do
  @moduledoc """
  The "Rules of the store" card of the Settings page: the switches and numbers of the areas
  (`MishkaCommerce.Store.Rule`), one group at a time. A switch is saved as it is pressed, a number in a window.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Settings
  alias MishkaCommerce.Store.Rule
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Shared.FormWindow
  alias MishkaGervaz.Table.Web.Live, as: Table
  alias MishkaGervaz.Toast

  @window "commerce-settings-rule"

  @impl true
  def mount(socket) do
    [group | _others] = groups = Rule.groups()
    {:ok, assign(socket, window: @window, groups: groups, group: group, rule: nil)}
  end

  @impl true
  def update(%{heard: {:row_action, "rule_switch", %{"id" => key, "on" => on?}}}, socket) do
    %{context: %{actor: actor, site_id: site_id}} = socket.assigns

    case known?(key, site_id) and Settings.put(actor, key, on? == true, site_id) do
      {:ok, _saved} -> Toast.send_toast(:ok, said(on? == true))
      _refused -> Toast.send_toast(:error, gettext("This could not be saved. Try again."))
    end

    refresh(socket)
    {:ok, socket}
  end

  def update(%{heard: {:row_action, "rule_change", %{"id" => key}}}, socket) do
    %{site_id: site_id} = socket.assigns.context
    rule = nil |> Rule.rows(site_id) |> Enum.find(&(&1.id == key and &1.kind == :number))
    if rule, do: open(rule)
    {:ok, assign(socket, :rule, rule)}
  end

  def update(%{heard: {:form_saved, _mode, %Rule{} = rule}}, socket) do
    Toast.send_toast(
      :ok,
      gettext("{$rule}: {$number} {$unit} now.",
        rule: rule.label,
        number: rule.value,
        unit: rule.unit || ""
      )
    )

    refresh(socket)
    {:ok, socket}
  end

  def update(%{heard: {:commerce, "store", _moment, _about}}, socket) do
    refresh(socket)
    {:ok, socket}
  end

  def update(%{heard: _message}, socket), do: {:ok, socket}
  def update(assigns, socket), do: {:ok, assign(socket, assigns)}

  @impl true
  def handle_event("group", %{"option" => group}, socket) do
    case group in socket.assigns.groups do
      true -> {:noreply, assign(socket, :group, group)}
      false -> {:noreply, socket}
    end
  end

  defp open(%{id: key}) do
    FormWindow.start(@window, key)
    send(self(), {:settings_window, :open, @window})
  end

  # Only a rule this card draws is written, whatever key is sent.
  defp known?(key, site_id),
    do: nil |> Rule.rows(site_id) |> Enum.any?(&(&1.id == key and &1.kind == :switch))

  defp said(true), do: gettext("Turned on.")
  defp said(false), do: gettext("Turned off.")

  defp refresh(%{assigns: %{group: group}}),
    do: send_update(Table, id: table(group), gervaz_refresh: true)

  defp table(group), do: "commerce-settings-rules-" <> group

  defp options(groups), do: Enum.map(groups, &%{value: &1, label: name(&1)})
  defp name("orders"), do: gettext("Orders")
  defp name("stock"), do: gettext("Stock")
  defp name("buyers"), do: gettext("Buyers")

  @impl true
  def render(assigns) do
    ~H"""
    <section id={@id} class={[Components.surface(), "p-5"]} data-testid="commerce-settings-rules-card">
      <Components.card_head
        title={gettext("Rules of the store")}
        sub={gettext("What the shop does by itself.")}
        class="items-start!"
      >
        <Components.segmented
          :if={length(@groups) > 1}
          options={options(@groups)}
          value={@group}
          event="group"
          target={@myself}
          label={gettext("Which rules")}
          testid="commerce-settings-rules-group"
        />
      </Components.card_head>
      <div class="mt-3.5">
        <.live_component
          module={Table}
          id={table(@group)}
          resource={Rule}
          current_user={@context.actor}
          fixed_filters={%{group: @group}}
        />
      </div>
      <.live_component
        module={FormWindow}
        id={@window}
        resource={Rule}
        current_user={@context.actor}
        title={(@rule && @rule.label) || gettext("Rules of the store")}
        sub={@rule && @rule.help}
        note={@rule && limits(@rule)}
        icon="sliders"
        width={420}
      />
    </section>
    """
  end

  defp limits(%{min: min, max: max}) when is_integer(min) and is_integer(max),
    do: gettext("A whole number from {$min} to {$max}.", min: min, max: max)

  defp limits(_rule), do: nil
end
