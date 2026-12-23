# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

for {name, event, what} <- [
      {MishkaCommerce.Mail.Hooks.Delivered, "mail:delivered", "the provider took"},
      {MishkaCommerce.Mail.Hooks.Failed, "mail:failed", "could not be sent"},
      {MishkaCommerce.Mail.Hooks.NotConfigured, "mail:not_configured",
       "found no provider when it was its turn"}
    ] do
  defmodule name do
    @moduledoc "Writes into the store's list (`MishkaCommerce.Mail.Letter`) that an email #{what}, on `#{event}` of the core's mailer."

    use MishkaInstaller.Event.Hook,
      event: event,
      initial: %{priority: 60}

    alias MishkaCommerce.Mail.Heard

    @impl true
    def call(%{delivery_id: id, site_id: site_id} = data) when is_binary(site_id) do
      if String.starts_with?(to_string(data[:purpose]), "commerce:"),
        do: Heard.of_delivery(id, site_id)

      {:reply, data}
    end

    def call(data), do: {:reply, data}
  end
end
