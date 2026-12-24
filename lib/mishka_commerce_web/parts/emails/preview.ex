# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Emails.Preview do
  @moduledoc """
  An email as its buyer gets it, with a sample in place of an order: the very HTML that is sent, in a frame that runs nothing and
  follows no link. It stands beside the list, and beside the form while somebody types.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Mail.{Html, Writer}

  @doc "The email in the words of the form while it is filled in, `nil` for a field left empty."
  @spec typed(map(), Phoenix.HTML.Form.t()) :: {:ok, struct()} | {:error, term()}
  def typed(%{kind: kind, about: about, words: words, code: code}, form) do
    typed = %{words | heading: said(form[:heading].value), text: said(form[:text].value)}
    Writer.sheet(kind, typed, code_of(form, code), about)
  end

  defp said(value) when is_binary(value), do: String.trim(value)
  defp said(_nothing), do: ""

  defp code_of(form, code) do
    case form[:code].value do
      typed when is_binary(typed) -> typed |> String.trim() |> filled()
      _untouched -> code
    end
  end

  defp filled(""), do: nil
  defp filled(code), do: code

  attr(:id, :string, required: true)
  attr(:sheet, :any, required: true, doc: "`{:ok, sheet}`, or why there is none")
  attr(:sender, :map, required: true)
  attr(:nonce, :string, default: nil)
  attr(:height, :integer, default: 560)

  @doc "The email in its frame, under who it is from and its subject."
  @spec mail(map()) :: Phoenix.LiveView.Rendered.t()
  def mail(%{sheet: {:ok, sheet}} = assigns) do
    assigns =
      assign(assigns,
        sheet: sheet,
        html: Html.render(sheet, assigns.nonce),
        dir: Languages.direction(sheet.language)
      )

    ~H"""
    <div
      id={@id}
      class="overflow-hidden rounded-[14px] border border-[#ecebe6] bg-[#f6f5f2]"
      data-testid={@id}
    >
      <div class="flex flex-col gap-[3px] border-b border-[#ecebe6] bg-white px-3.5 py-[11px]">
        <span class="text-[11.5px] text-[#6b6963] [overflow-wrap:anywhere]">
          <bdi class="font-bold text-[#17161a]">{@sender.name}</bdi>
          <bdi>&lt;{@sender.address}&gt;</bdi>
        </span>
        <span
          dir={@dir}
          lang={@sheet.language}
          class="text-[12.5px] font-bold text-[#17161a] [overflow-wrap:anywhere]"
          data-testid={@id <> "-subject"}
        >
          {@sheet.subject}
        </span>
      </div>
      <iframe
        id={@id <> "-frame"}
        srcdoc={@html}
        sandbox=""
        title={gettext("The email as the buyer sees it")}
        class="block w-full border-0"
        style={"height: #{@height}px"}
      ></iframe>
    </div>
    """
  end

  def mail(assigns) do
    ~H"""
    <p
      id={@id}
      class="m-0 rounded-[14px] border border-[#ecebe6] bg-[#f6f5f2] p-5 text-xs font-medium text-[#6f6d68]"
      data-testid={@id}
    >
      {gettext("Write a heading and a text to see the email.")}
    </p>
    """
  end
end
