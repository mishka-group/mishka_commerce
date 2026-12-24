# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Html do
  @moduledoc """
  An email as HTML (`MishkaCommerce.Mail.Sheet`). Mail programs read little of what a browser does, so:

    * it is laid out with tables, and every style that matters stands on its element. The `<style>` in the head holds only what a
      program may leave out: the dark colours and the small screen;
    * no script, no font to load, no picture that carries a word. A tile of colour stands behind each picture, for who blocks them;
    * it says it can be dark (`color-scheme`), and has its own dark colours, so a program does not guess them;
    * `dir` stands on the page and on the outer table, as some programs drop the page. What somebody typed is in a `<bdi>`;
    * a value stands at the left or the right by name, since `end` follows its own letters and puts a number of an Arabic email astray.

  Everything said is escaped by HEEx: no text of a store, a buyer or a plugin is HTML.
  """

  use Phoenix.Component

  alias MishkaCmsCore.Runtime.Languages

  @font "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif"
  @serif "Fraunces,Georgia,'Times New Roman',serif"

  @doc "The whole page of the email. `nonce` lets its `<style>` stand in a page of the admin, for a preview."
  @spec render(struct(), String.t() | nil) :: String.t()
  def render(sheet, nonce \\ nil) do
    %{
      sheet: sheet,
      nonce: nonce,
      dir: Languages.direction(sheet.language),
      far: far(Languages.direction(sheet.language)),
      font: @font,
      serif: @serif
    }
    |> page()
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  defp far("rtl"), do: "left"
  defp far(_ltr), do: "right"

  defp page(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang={@sheet.language} dir={@dir}>
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="color-scheme" content="light dark" />
        <meta name="supported-color-schemes" content="light dark" />
        <title>{@sheet.subject}</title>
        <style nonce={@nonce}>
          :root { color-scheme: light dark; supported-color-schemes: light dark; }
          a { color: inherit; }
          @media (max-width: 520px) { .pad { padding: 22px 18px !important; } .out { padding: 14px 8px !important; } }
          @media (prefers-color-scheme: dark) {
            .out { background: #17161a !important; }
            .card { background: #232228 !important; border-color: #3a3841 !important; }
            .ink { color: #f4f3ef !important; }
            .soft { color: #c3c0b8 !important; }
            .rule { border-color: #3a3841 !important; }
            .press { background: #f4f3ef !important; }
            .press a { color: #17161a !important; }
          }
        </style>
      </head>
      <body style="margin:0;padding:0;">
        <table
          role="presentation"
          dir={@dir}
          width="100%"
          cellpadding="0"
          cellspacing="0"
          border="0"
          class="out"
          style={"background:#f6f5f2;padding:28px 12px;font-family:#{@font};"}
        >
          <tr>
            <td align="center">
              <table
                role="presentation"
                width="100%"
                cellpadding="0"
                cellspacing="0"
                border="0"
                class="card"
                style="max-width:520px;background:#ffffff;border:1px solid #ecebe6;border-radius:12px;"
              >
                <tr>
                  <td class="pad" style="padding:28px 30px;">
                    <.store store={@sheet.store} />
                    <p
                      :if={@sheet.test}
                      style="margin:18px 0 0;padding:9px 12px;border-radius:8px;background:#fdf3d7;color:#6b4a00;font-size:13px;font-weight:700;"
                    >
                      {@sheet.test}
                    </p>
                    <h1
                      class="ink"
                      style={"margin:20px 0 0;font-family:#{@serif};font-size:22px;line-height:1.25;font-weight:600;color:#17161a;"}
                    >
                      {@sheet.heading}
                    </h1>
                    <p
                      :if={@sheet.greeting}
                      class="ink"
                      style="margin:12px 0 0;font-size:15px;line-height:1.55;color:#17161a;"
                    >
                      {@sheet.greeting}
                    </p>
                    <p
                      :for={part <- parts(@sheet.text)}
                      class="ink"
                      style="margin:8px 0 0;font-size:15px;line-height:1.55;color:#17161a;"
                    >
                      {part}
                    </p>
                    <.bought :if={@sheet.lines != []} lines={@sheet.lines} far={@far} />
                    <.rows :if={@sheet.rows != []} rows={@sheet.rows} far={@far} />
                    <.code :if={@sheet.code} code={@sheet.code} />
                    <.button :if={@sheet.button} button={@sheet.button} />
                    <.foot sheet={@sheet} />
                  </td>
                </tr>
              </table>
            </td>
          </tr>
        </table>
      </body>
    </html>
    """
  end

  @doc "The paragraphs of a text, one for each line that is not empty."
  @spec parts(String.t()) :: [String.t()]
  def parts(text),
    do:
      text |> String.split(["\r\n", "\n"]) |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))

  defp store(assigns) do
    ~H"""
    <table role="presentation" cellpadding="0" cellspacing="0" border="0">
      <tr>
        <td
          width="30"
          height="30"
          align="center"
          valign="middle"
          style={"width:30px;height:30px;border-radius:8px;background:#{@store.color};color:#{@store.ink};font-size:14px;font-weight:700;"}
        >
          <img
            :if={@store.logo}
            src={@store.logo}
            width="30"
            height="30"
            alt=""
            style="display:block;width:30px;height:30px;border-radius:8px;object-fit:cover;border:0;"
          />
          <span :if={!@store.logo} aria-hidden="true">{String.first(@store.name)}</span>
        </td>
        <td
          class="ink"
          style="padding-inline-start:10px;font-size:14px;font-weight:700;color:#17161a;"
        >
          <bdi>{@store.name}</bdi>
        </td>
      </tr>
    </table>
    """
  end

  defp bought(assigns) do
    ~H"""
    <table
      role="presentation"
      width="100%"
      cellpadding="0"
      cellspacing="0"
      border="0"
      style="margin-top:18px;"
    >
      <tr :for={line <- @lines}>
        <td
          width="42"
          class="rule"
          style="width:42px;padding:8px 0;border-top:1px solid #ecebe6;"
          valign="middle"
        >
          <table role="presentation" cellpadding="0" cellspacing="0" border="0">
            <tr>
              <td
                width="30"
                height="30"
                style={"width:30px;height:30px;border-radius:7px;background:#{line.color};font-size:0;line-height:0;"}
              >
                <img
                  :if={line.photo}
                  src={line.photo}
                  width="30"
                  height="30"
                  alt=""
                  style="display:block;width:30px;height:30px;border-radius:7px;object-fit:cover;border:0;"
                />
              </td>
            </tr>
          </table>
        </td>
        <td
          class="rule ink"
          style="padding:8px 0;border-top:1px solid #ecebe6;font-size:14px;color:#17161a;"
          valign="middle"
        >
          <bdi>{line.name}</bdi>
          <span class="soft" style="color:#5c5a54;">&times;&nbsp;{line.quantity}</span>
          <span :if={line.note} class="soft" style="display:block;font-size:12px;color:#5c5a54;">
            <bdi>{line.note}</bdi>
          </span>
        </td>
        <td
          class="rule ink"
          align={@far}
          style={"padding:8px 0;border-top:1px solid #ecebe6;font-size:14px;white-space:nowrap;color:#17161a;" <> edge(@far, 12)}
          valign="middle"
        >
          <bdi :if={line.amount}>{line.amount}</bdi>
        </td>
      </tr>
    </table>
    """
  end

  defp rows(assigns) do
    ~H"""
    <table
      role="presentation"
      width="100%"
      cellpadding="0"
      cellspacing="0"
      border="0"
      style="margin-top:12px;"
    >
      <tr :for={row <- @rows}>
        <td
          class={if row.strong, do: "rule ink", else: "rule soft"}
          style={"padding:6px 0;border-top:1px solid #ecebe6;font-size:14px;" <> weight(row)}
          valign="top"
        >
          {row.label}
        </td>
        <td
          class="rule ink"
          align={@far}
          style={"padding:6px 0;border-top:1px solid #ecebe6;font-size:14px;" <> edge(@far, 14) <> weight(%{strong: row.strong, value: true})}
          valign="top"
        >
          <bdi :for={part <- parts(row.value)} style="display:block;">{part}</bdi>
        </td>
      </tr>
    </table>
    """
  end

  defp edge("left", gap), do: "padding-right:#{gap}px;text-align:left;"
  defp edge(_right, gap), do: "padding-left:#{gap}px;text-align:right;"

  defp weight(%{strong: true}), do: "font-weight:700;color:#17161a;"
  defp weight(%{value: true}), do: "color:#17161a;"
  defp weight(_label), do: "color:#5c5a54;"

  defp code(assigns) do
    ~H"""
    <p
      class="rule ink"
      style="margin:18px 0 0;padding:12px 14px;border:1px dashed #a8a5a0;border-radius:10px;font-size:14px;color:#17161a;"
    >
      {@code.label}
      <strong dir="ltr" style="font-family:Menlo,Consolas,monospace;letter-spacing:.04em;">{@code.value}</strong>
    </p>
    """
  end

  defp button(assigns) do
    ~H"""
    <table role="presentation" cellpadding="0" cellspacing="0" border="0" style="margin-top:22px;">
      <tr>
        <td class="press" style="border-radius:10px;background:#17161a;">
          <a
            href={@button.href}
            style="display:inline-block;padding:13px 22px;font-size:15px;font-weight:700;color:#ffffff;text-decoration:none;"
          >
            {@button.label}
          </a>
        </td>
      </tr>
    </table>
    """
  end

  defp foot(assigns) do
    ~H"""
    <p
      class="rule soft"
      style="margin:26px 0 0;padding-top:14px;border-top:1px solid #ecebe6;font-size:12px;line-height:1.6;color:#5c5a54;"
    >
      {@sheet.store.reply}<br />
      <bdi>{@sheet.store.name}</bdi><span :if={@sheet.store.address}>,
      <bdi>{@sheet.store.address}</bdi></span>
      <span :if={@sheet.stop}>
        <br />{@sheet.stop.why}
        <a href={@sheet.stop.href} style="color:inherit;">{@sheet.stop.label}</a>
      </span>
    </p>
    """
  end
end
