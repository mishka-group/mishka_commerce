# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Paper do
  @moduledoc """
  A page to print: sheets of paper with a bar over them that is not on the paper.

      <Paper.sheets title={gettext("Packing slips")} note={gettext("There is no price on it.")} language={@language} nonce={@nonce}>
        <article>...</article>
      </Paper.sheets>

  Each `article` is a sheet. A controller renders it with no layout.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages

  attr(:title, :string, required: true)
  attr(:note, :string, required: true)
  attr(:language, :string, required: true)
  attr(:nonce, :string, default: nil)
  slot(:inner_block, required: true)

  @doc "The whole page."
  @spec sheets(map()) :: Phoenix.LiveView.Rendered.t()
  def sheets(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang={@language} dir={Languages.direction(@language)}>
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{@title}</title>
        <style nonce={@nonce}>
          body { font: 14px/1.45 system-ui, sans-serif; color: #17161a; margin: 0; background: #f2f1ec; }
          nav { position: sticky; top: 0; display: flex; gap: 12px; align-items: center; padding: 12px 20px; background: #fff; border-bottom: 1px solid #ecebe6; }
          nav button { font: inherit; font-weight: 700; padding: 10px 18px; border-radius: 10px; border: 0; background: #17161a; color: #fff; cursor: pointer; }
          article { background: #fff; max-width: 720px; margin: 20px auto; padding: 36px 40px; box-sizing: border-box; break-after: page; }
          article:last-of-type { break-after: auto; }
          header { display: flex; justify-content: space-between; gap: 20px; }
          h1 { font-size: 22px; margin: 0; } h2 { font-size: 12px; margin: 0 0 4px; color: #5c5a54; }
          address { font-style: normal; } section { margin-top: 24px; display: flex; gap: 40px; flex-wrap: wrap; }
          ul { list-style: none; margin: 24px 0 0; padding: 0; } li { display: grid; grid-template-columns: 24px 52px 1fr 180px; gap: 8px; padding: 9px 0; border-bottom: 1px solid #d9d7d0; }
          i { width: 16px; height: 16px; border: 1.5px solid #17161a; border-radius: 3px; }
          small { color: #5c5a54; } .stop { font-weight: 700; border: 2px solid #8a5a00; color: #8a5a00; padding: 2px 8px; }
          .label address { font-size: 26px; line-height: 1.35; font-weight: 600; margin-top: 28px; }
          @media print { nav { display: none; } body { background: #fff; } article { margin: 0; padding: 0; max-width: none; } }
        </style>
      </head>
      <body>
        <nav>
          <button type="button" id="print">{gettext("Print")}</button>
          <span>{@note}</span>
        </nav>
        {render_slot(@inner_block)}
        <script nonce={@nonce}>
          document.getElementById("print").addEventListener("click", function () { window.print(); });
        </script>
      </body>
    </html>
    """
  end

  attr(:lines, :list,
    required: true,
    doc: "what is in it, each with `name`, `variant_name`, `sku` and `quantity`"
  )

  @doc "The items on a sheet, each with a box to tick."
  @spec items(map()) :: Phoenix.LiveView.Rendered.t()
  def items(assigns) do
    ~H"""
    <ul>
      <li>
        <small></small>
        <small>{gettext("Units")}</small>
        <small>{gettext("Item")}</small>
        <small>{gettext("SKU")}</small>
      </li>
      <li :for={line <- @lines}>
        <i></i>
        <strong>{MishkaCmsCore.Localized.number(line.quantity)}</strong>
        <div>
          <bdi>{line.name}</bdi>
          <div :if={line.variant_name not in [nil, ""]}>
            <small><bdi>{line.variant_name}</bdi></small>
          </div>
        </div>
        <bdi>{line.sku}</bdi>
      </li>
    </ul>
    """
  end
end
