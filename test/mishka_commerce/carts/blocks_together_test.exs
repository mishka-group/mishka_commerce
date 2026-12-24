# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.BlocksTogetherTest do
  @moduledoc """
  Two blocks of one runtime page that show the same thing say the same after one press, with no second read and no patch of the address:
  the one that was pressed hands the answer to the other by its name (`Phoenix.LiveView.send_update/2` over
  `MishkaCmsCore.Runtime.LiveViewHelpers.resolve_component/2`). The cart rests on it. A compiled block is a module of the whole node, so it
  is `async: false`.
  """

  use MishkaCommerce.Test.Case, async: false

  import Phoenix.LiveViewTest

  alias MishkaCmsCore.Runtime.Component
  alias MishkaCommerce.VisitorPage

  @moduletag :integration

  @press """
  units = socket.assigns.units + 1

  for name <- ["proof-icon", "proof-gone"],
      {:ok, module} <- [MishkaCmsCore.Runtime.LiveViewHelpers.resolve_component(name, site_name())],
      do: Phoenix.LiveView.send_update(module, id: name, units: units)

  {:noreply, Phoenix.Component.assign(socket, units: units)}
  """

  defp block!(world, name, template, helpers) do
    site_name = %{
      "name" => "site_name",
      "args" => "",
      "code" => "__MODULE__.__component_information__([:private, :site])"
    }

    Ash.create!(
      Component,
      %{
        site_id: site_id(world),
        name: name,
        type: "general",
        format: :heex,
        stateful: true,
        active: true,
        precompile: false,
        template: template,
        attrs: [
          %{"name" => "units", "type" => "integer", "opts" => %{"default" => 1}},
          %{"name" => "rest", "type" => "global", "opts" => %{}}
        ],
        helpers: [site_name | helpers]
      },
      action: :master_create,
      authorize?: false,
      context: %{page_code: :package}
    )
  end

  test "a press in one block is shown by the other, and one that is not on the page is no fault" do
    world = store(world(), :kiln)

    block!(
      world,
      "proof-lines",
      ~s|<div><button phx-click="more" phx-target={@myself}>More</button><b data-role="lines">{@units}</b></div>|,
      [%{"name" => "handle_event", "args" => ~s|"more", _params, socket|, "code" => @press}]
    )

    block!(world, "proof-icon", ~s|<i data-role="icon">{@units}</i>|, [])
    block!(world, "proof-gone", ~s|<i>{@units}</i>|, [])

    site = store(world).site.name

    page =
      VisitorPage.written(world, """
      <div>
        <.component component_name="proof-icon" site="#{site}" id="proof-icon" />
        <p>{@query_params["q"]}</p>
        <.component component_name="proof-lines" site="#{site}" id="proof-lines" />
      </div>
      """)

    {:ok, view, _html} = VisitorPage.open(world, page, params: %{"q" => "kept"})
    assert has_element?(view, "[data-role=icon]", "1")

    for units <- 2..3 do
      view |> element("button") |> render_click()
      assert has_element?(view, "[data-role=lines]", "#{units}")
      assert has_element?(view, "[data-role=icon]", "#{units}")
    end

    assert has_element?(view, "p", "kept")
  end
end
