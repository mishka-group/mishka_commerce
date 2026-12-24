# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.Texting do
  @moduledoc "Tells a buyer on the phone that a parcel left. The gateway of a test is the process that `told_to/1` names."

  use MishkaCommerce.Plugin.EmailChannel,
    key: "my_shop.sms",
    label: "SMS",
    summary: "A short message to the phone of the order.",
    icon: "phone"

  @impl true
  def takes?(message, _site_id), do: message.phone != nil and message.email == "shipped"

  @impl true
  def send(%{phone: "+1 555 0199"}, _site_id), do: {:refused, "The number does not exist."}
  def send(%{phone: "+1 555 0198"}, _site_id), do: {:error, "The gateway did not answer."}

  def send(message, _site_id) do
    Kernel.send(self(), {:texted, message})
    {:ok, "sms-" <> message.id}
  end
end
