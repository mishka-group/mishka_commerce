# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.EmailWord do
  @moduledoc """
  A word in braces a seller may write in the text of an email, filled for each buyer (`commerce:emails:words`).

      defmodule MyShop.Points do
        use MishkaCommerce.Plugin.EmailWord,
          key: "my_shop.points",
          label: "Loyalty points",
          summary: "How many points the buyer has.",
          word: "points",
          example: "120"

        @impl true
        def value(%{customer_id: nil}, _site_id), do: {:ok, "0"}
        def value(%{customer_id: id}, _site_id), do: {:ok, MishkaCmsCore.Localized.number(points(id))}
      end

  The seller writes `{points}`. `value/2` runs in the language of the email, as it is sent, with

      %{email: "confirm", language: "es", customer_id: _, order: %MishkaCommerce.Orders.Facts{} | nil}

  and answers `{:ok, text}`. The text is text: what looks like HTML in it is shown as it is written. One that answers another thing,
  or fails, stops the email, which is tried again, so a buyer never reads a brace.

  `use MishkaCommerce.Test.EmailWordCase, plugin: MyShop.Points` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :word, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z][a-z0-9_]{1,29}$)",
      doc: "What is written between the braces. `name`, `days` and `store` are Commerce's own."

    field :example, String.t(),
      enforce: true,
      doc: "What stands for it in the preview and in a test."

    field :emails, list(String.t()),
      default: [],
      doc: "The keys of the emails it can be used in, all of them when left out."

    callback :value, [about :: map(), site_id :: String.t()], {:ok, String.t()},
      doc: "What it is for this buyer, in the language that is spoken."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.emails_words()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
