# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces do
  @moduledoc """
  The pieces page: every table template, form template and field type of Commerce on sample rows, for the
  people who build a page and for the tests. It is compiled in `:dev` and `:test` alone (`dev/` in
  `mix.exs`), is in no menu, and is mounted by the test router and nothing else.

  Each half is a LiveView of its own around `shell/1`: the tables' (`MishkaCommerceWeb.Pieces.Tables`)
  and the forms' (`MishkaCommerce.Samples.FormsPage`), each reached when its module is there.
  """

  use Phoenix.Component

  alias MishkaCommerceWeb.Components

  @path "/admin/dashboard/commerce-pieces"
  @halves [
    {"tables", "Tables", MishkaCommerceWeb.Pieces.Tables},
    {"forms", "Forms", MishkaCommerce.Samples.FormsPage}
  ]

  @doc "The page's head with the two halves, around the inner block."
  attr(:half, :string, required: true)
  attr(:user, :any, required: true)
  attr(:nonce, :string, default: nil)
  slot(:inner_block, required: true)

  @spec shell(map()) :: Phoenix.LiveView.Rendered.t()
  def shell(assigns) do
    assigns = assign(assigns, path: @path, halves: halves())

    ~H"""
    <div class="flex flex-col gap-6" data-testid="commerce-pieces">
      <Components.design_styles nonce={@nonce} user={@user} />
      <Components.page_head title="Pieces" testid="commerce-pieces-head">
        <:sub>Every piece a Commerce page is made of, on sample rows.</:sub>
        <:actions>
          <Components.action_button
            :for={{key, label, _module} <- @halves}
            navigate={"#{@path}/#{key}"}
            aria-current={key == @half && "page"}
          >
            {label}
          </Components.action_button>
        </:actions>
      </Components.page_head>
      {render_slot(@inner_block)}
    </div>
    """
  end

  defp halves,
    do: Enum.filter(@halves, fn {_key, _label, module} -> Code.ensure_loaded?(module) end)

  @doc "One piece under its name."
  attr(:name, :string, required: true)
  attr(:for, :string, required: true, doc: "the pages that use it")
  slot(:inner_block, required: true)

  @spec piece(map()) :: Phoenix.LiveView.Rendered.t()
  def piece(assigns) do
    ~H"""
    <section class="min-w-0">
      <h2 class={["m-0 text-base font-semibold text-[#17161a]", Components.space_font()]}>{@name}</h2>
      <p class="mt-0.5 mb-2.5 text-xs font-medium text-[#6f6d68]">{@for}</p>
      {render_slot(@inner_block)}
    </section>
    """
  end
end
