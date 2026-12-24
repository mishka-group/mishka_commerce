# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Custom.FieldsCard do
  @moduledoc """
  The card of an order's or a customer's page with what they have in the custom fields of the store, and the window that changes it
  (`MishkaCommerce.Custom.FieldsForm`). A store with no such field gets no card.

      <.live_component module={FieldsCard} id="commerce-order-fields" record={:order} of={@order} user={@user} />

  The page is told of a save as `{:form_saved, _mode, %FieldsForm{}}`, and hands the record again once it read it.
  """

  use Phoenix.LiveComponent
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Custom.{Fields, FieldsForm}
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.CustomFields
  alias MishkaCommerceWeb.Shared.FormWindow

  @impl true
  def update(%{record: record, of: %{site_id: site_id} = of} = assigns, socket) do
    asked = CustomFields.asked(record, site_id)

    new_socket =
      socket |> assign(assigns) |> assign(any?: asked != [], rows: rows(asked, record, of))

    {:ok, new_socket}
  end

  defp rows([], _record, _of), do: []

  defp rows(asked, record, %{id: id, site_id: site_id} = of) do
    language = Gettext.get_locale(MishkaCmsCore.Gettext)
    %{^id => shown} = Fields.shown([of], record, nil, site_id, language)
    keys = Enum.map(asked, & &1.field.key)
    Enum.filter(shown, &(&1.key in keys))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class={!@any? && "hidden"}>
      <Components.card
        :if={@any?}
        title={gettext("Custom fields")}
        sub={gettext("What your store asks beside the usual.")}
        testid={"#{@id}-card"}
      >
        <:tools>
          <Components.action_button
            variant={:small}
            icon="edit"
            phx-click={FormWindow.open(@id <> "-form")}
            aria-haspopup="dialog"
            data-testid={"#{@id}-change"}
          >
            {if @rows == [], do: gettext("Fill in"), else: gettext("Change")}
          </Components.action_button>
        </:tools>
        <Components.facts :if={@rows != []} lines testid={"#{@id}-facts"}>
          <:fact :for={row <- @rows} label={row.name}>
            <a
              :if={row.href}
              href={row.href}
              target="_blank"
              rel="noopener noreferrer"
              class="text-[#4f4bcc]"
            >
              <bdi>{row.said}</bdi>
            </a>
            <bdi :if={!row.href}>{row.said}</bdi>
          </:fact>
        </Components.facts>
        <p :if={@rows == []} class="m-0 text-[12px] font-medium text-[#6f6d68]">
          {gettext("Nothing is filled in yet.")}
        </p>
      </Components.card>
      <.live_component
        :if={@any?}
        module={FormWindow}
        id={@id <> "-form"}
        resource={FieldsForm}
        current_user={@user}
        title={gettext("Custom fields")}
        icon="list"
        defaults={
          %{record: @record, record_id: @of.id, site_id: @of.site_id, custom: @of.custom || %{}}
        }
      />
    </div>
    """
  end
end
