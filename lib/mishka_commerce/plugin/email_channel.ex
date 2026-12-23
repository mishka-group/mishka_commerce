# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.EmailChannel do
  @moduledoc """
  Another way the messages of a store go to its buyers, beside email: an SMS or a chat app (`commerce:emails:channels`).

      defmodule MyShop.Texting do
        use MishkaCommerce.Plugin.EmailChannel,
          key: "my_shop.sms",
          label: "SMS",
          summary: "A short message to the phone of the order.",
          icon: "phone"

        @impl true
        def takes?(message, _site_id), do: message.phone != nil and message.email in ["shipped", "pickready"]

        @impl true
        def send(message, _site_id) do
          case MyShop.Gateway.text(message.phone, message.plain, idempotency_key: message.id) do
            {:ok, id} -> {:ok, id}
            {:error, :unknown_number} -> {:refused, "The number does not exist."}
            {:error, _no_answer} -> {:error, "The gateway did not answer."}
          end
        end
      end

  Each message is a row of its own beside the email's, sent by a job of its own, so a gateway that is down keeps no email back.

    * `takes?/2` is asked first; `false` leaves the message to the others, and the seller sees no row of it;
    * `send/2` runs in the job, outside a transaction, and may be tried again: hand the gateway the `id` of the message, the same
      each time, so nobody is told twice. `{:error, sentence}` is tried again, `{:refused, sentence}` is final.

  An advert reaches a channel only for a customer who said yes to SMS, whatever they said of emails. A test order reaches none.

  `use MishkaCommerce.Test.EmailChannelCase, plugin: MyShop.Texting` proves one.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  defmodule Message do
    @moduledoc "One message as a channel gets it. The phone, the address and the name are the buyer's: keep them out of every log."
    use GuardedStruct

    guardedstruct do
      field :id, String.t(), enforce: true, doc: "The same each time it is tried."
      field :email, String.t(), enforce: true, doc: "Which of the emails it is: `shipped`."
      field :language, String.t(), enforce: true
      field :to, String.t(), doc: "The email address of the buyer."
      field :phone, String.t()
      field :name, String.t()
      field :subject, String.t(), enforce: true
      field :plain, String.t(), enforce: true, doc: "All of it as plain text, with its link."
      field :text, String.t(), enforce: true, doc: "The one or two sentences alone."
      field :link, String.t(), doc: "Where its button goes."
      field :order, struct(), doc: "The facts of the order (`MishkaCommerce.Orders.Facts`)."
    end
  end

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(), default: "chat", doc: "The icon of its row."

    callback :takes?, [message :: Message.t(), site_id :: String.t()], boolean(),
      doc: "Whether it carries this message."

    callback :send,
             [message :: Message.t(), site_id :: String.t()],
             {:ok, String.t() | nil} | {:error, String.t()} | {:refused, String.t()},
             doc: "Sends it, and answers what the gateway calls it."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.emails_channels()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
