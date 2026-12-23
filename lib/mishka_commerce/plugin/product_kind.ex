# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ProductKind do
  @moduledoc """
  A kind of product: what a line of it is once it is paid (ADR 0013). `physical` is built in, with stock,
  a weight and a parcel. A plugin adds another: a service that is booked, a voucher, or goods another
  package hands out, such as a file, a licence key or access to something, that ends when the money
  goes back.

      defmodule MyShop.Voucher do
        use MishkaCommerce.Plugin.ProductKind,
          key: "my_shop.voucher",
          label: "Gift voucher",
          summary: "Sends a code worth the price."

        @impl true
        def editor_section(:product), do: MyShop.Voucher.Fields
        def editor_section(:variant), do: nil

        ...
      end

  `MishkaCommerce.Test.Kinds.Voucher` is a whole one, and
  `use MishkaCommerce.Test.ProductKindCase, plugin: MyShop.Voucher` proves one.

  ## Before the sale

  The product editor draws the struct `editor_section/1` names, for the product and for each variant,
  and keeps its values in `kind_data`. A cart asks `needs_delivery?/1`, `tracks_stock?/1` and
  `can_sell/2` with a `MishkaCommerce.Plugin.ProductKind.Sold`. These four are fast and write nothing.

  `icon: "gift"` beside the key is what its products have on their tile until a seller picks another
  (`MishkaCommerce.Catalogue.Look`).

  ## After it

  Once the order is paid, each line is given to `fulfil/2` as a `MishkaCommerce.Plugin.ProductKind.Line`,
  in a job of its own. Money that goes back, an order that is cancelled or a dispute that is lost calls
  `revoke/3` with how many units it takes back, and a dispute that is won calls `restore/2`. What was
  sold is on the line as it was then, so a later change of the product changes no order.

  A job runs again when it was stopped, so each of these is **idempotent on the line's id**: the second
  call answers what the first did and hands out nothing twice.

  ## What a kind never does

  It takes no money, sends no receipt, makes no customer and counts no sale: Commerce does each once.
  What a buyer is to read or open goes through `buyer_parts/2`, onto the order's page and into its
  mail.

  Commerce asks a kind through `MishkaCommerce.Catalogue.Kinds`, so one that raises refuses a sale and
  breaks no page.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Plugin.ProductKind.{Buyer, Line, Part, Sold}

  @typedoc "Why units are taken back."
  @type reason :: :refunded | :cancelled | :dispute_lost

  @typedoc "How a line stands, with one line of detail for the store's own page."
  @type standing :: %{
          state: :waiting | :done | :held | :revoked | :failed,
          detail: String.t() | nil
        }

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(),
      default: "box",
      derives: "validate(string, regex=^[a-z][a-z0-9-]{0,79}$)",
      doc:
        "The icon of its products until a seller picks another: one of Commerce's, `gift`, or a class of the core's icon library."

    callback :editor_section, [of :: :product | :variant], module() | nil,
      doc: "The guarded_struct of what it keeps for a product or a variant, or nil for nothing."

    callback :needs_delivery?, [sold :: Sold.t()], boolean(),
      doc:
        "Whether it goes in a parcel. A cart of only such that do not asks no address and no rate."

    callback :tracks_stock?, [sold :: Sold.t()], boolean(),
      doc: "Whether the store counts its units."

    callback :can_sell,
             [sold :: Sold.t(), quantity :: pos_integer()],
             :ok | {:refuse, String.t()},
             doc: "Whether so many may be sold now, else a sentence for the buyer."

    callback :fulfil,
             [line :: Line.t(), buyer :: Buyer.t()],
             {:ok, String.t()} | {:hold, String.t()} | {:error, String.t()},
             doc:
               "Hands the paid line out and answers its own reference. A hold waits for the store with a sentence; an error is tried again."

    callback :revoke,
             [line :: Line.t(), units :: pos_integer(), why :: reason()],
             :ok | {:error, String.t()},
             doc: "Takes so many units back, and what was handed out for them."

    callback :restore,
             [line :: Line.t(), units :: pos_integer()],
             :ok | {:error, String.t()},
             doc: "Gives taken units back."

    callback :buyer_parts, [line :: Line.t(), buyer :: Buyer.t()], [Part.t()],
      doc:
        "What the buyer got, for their order's page and its mail. Nothing before it is fulfilled."

    callback :line_state, [line :: Line.t()], standing(),
      doc: "How the line stands, for the store's own order page."

    callback :erase, [buyer :: Buyer.t(), site_id :: String.t()], :ok | {:error, String.t()},
      doc: "Forgets who the buyer is. What the books need stays, without a name."

    callback :export, [buyer :: Buyer.t(), site_id :: String.t()], {:ok, [map()]},
      doc: "What it keeps about the buyer, for the buyer."

    callback :numbers,
             [site_id :: String.t(), days :: Date.Range.t()],
             %{String.t() => integer()},
             doc: "Counts for a report, by a word each: how many were handed out.",
             optional: true
  end

  @doc "The event the kinds join."
  @spec event() :: String.t()
  def event, do: MishkaCommerce.Events.product_edit_kinds()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end
