# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Page do
  @moduledoc """
  Draws what a link of an email opens (`MishkaCommerceWeb.MailController`): the store, a heading, a text, what an order comes to, and
  buttons that send a form. It looks like the email, works without a script, and is in the language of the email.
  """

  use Phoenix.Component

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Mail.Html

  @doc """
  The page. `buttons` are `%{label:, action:, name:, value:}`, each a form that is sent when it is pressed; `link` is
  `%{label:, href:}`.
  """
  @spec render(map()) :: iodata()
  def render(page) do
    %{buttons: [], lines: [], rows: [], link: nil, text: nil, nonce: nil}
    |> Map.merge(page)
    |> Map.put(:dir, Languages.direction(page.language))
    |> html()
    |> Phoenix.HTML.Safe.to_iodata()
  end

  defp html(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang={@language} dir={@dir}>
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="robots" content="noindex, nofollow" />
        <meta name="referrer" content="no-referrer" />
        <meta name="color-scheme" content="light dark" />
        <title>{@heading}</title>
        <style nonce={@nonce}>
          body { margin: 0; padding: 28px 12px; background: #f6f5f2; color: #17161a; font: 16px/1.55 system-ui, sans-serif; }
          main { max-width: 480px; margin: 0 auto; background: #fff; border: 1px solid #ecebe6; border-radius: 12px; padding: 28px 24px; }
          h1 { font: 600 24px/1.25 Fraunces, Georgia, serif; margin: 14px 0 0; }
          p { margin: 10px 0 0; } .store { font-weight: 700; font-size: 14px; margin: 0; }
          dl { margin: 18px 0 0; } dl div { display: flex; justify-content: space-between; gap: 16px; padding: 8px 0; border-top: 1px solid #ecebe6; }
          dt { color: #5c5a54; } dd { margin: 0; text-align: end; } dd bdi { display: block; } [dir=rtl] dd { text-align: left; } dt small { display: block; } .strong dt, .strong dd { font-weight: 700; color: inherit; }
          form { margin: 18px 0 0; } button { font: inherit; font-weight: 700; width: 100%; min-height: 48px; padding: 10px 18px; border: 0; border-radius: 10px; background: #17161a; color: #fff; cursor: pointer; }
          form + form { margin-top: 10px; } a { color: inherit; }
          button:focus-visible, a:focus-visible { outline: 3px solid #5b57d6; outline-offset: 2px; }
          @media (prefers-color-scheme: dark) {
            body { background: #17161a; color: #f4f3ef; } main { background: #232228; border-color: #3a3841; }
            dl div { border-color: #3a3841; } dt { color: #c3c0b8; } button { background: #f4f3ef; color: #17161a; }
          }
        </style>
      </head>
      <body>
        <main>
          <p class="store"><bdi>{@store}</bdi></p>
          <h1>{@heading}</h1>
          <p :for={part <- Html.parts(@text || "")}>{part}</p>
          <dl :if={@lines != [] or @rows != []}>
            <div :for={line <- @lines}>
              <dt>
                <bdi>{line.name}</bdi>
                &times;&nbsp;{line.quantity}<small :if={line[:note]}><bdi>{line.note}</bdi></small>
              </dt>
              <dd><bdi>{line.amount}</bdi></dd>
            </div>
            <div :for={row <- @rows} class={row.strong && "strong"}>
              <dt>{row.label}</dt>
              <dd><bdi :for={part <- Html.parts(row.value)}>{part}</bdi></dd>
            </div>
          </dl>
          <form :for={button <- @buttons} method="post" action={button.action}>
            <input :if={button[:name]} type="hidden" name={button.name} value={button.value} />
            <button type="submit">{button.label}</button>
          </form>
          <p :if={@link}><a href={@link.href}>{@link.label}</a></p>
        </main>
      </body>
    </html>
    """
  end
end
