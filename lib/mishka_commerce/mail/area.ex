# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Area do
  @moduledoc """
  The mail area: the emails a store sends (`MishkaCommerce.Mail`), the admin page Emails, and the pages their links open.
  """

  @behaviour MishkaCommerce.Area

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Mail.{Hooks, Words}
  alias MishkaCommerce.Settings
  alias MishkaCommerceWeb.{EmailTextsExportController, MailController}
  alias MishkaCommerceWeb.Live.Admin.Dashboard.Emails

  @permission ["admin:dashboard:commerce:storefront", "admin:api:commerce:storefront"]

  @impl true
  def plugins,
    do: [
      Hooks.Delivered,
      Hooks.Failed,
      Hooks.NotConfigured,
      Hooks.Words,
      Hooks.Team.Placed,
      Hooks.Team.Low
    ]

  @impl true
  def routes(:admin) do
    [
      {:live, "/commerce/emails", Emails.Index, :index},
      {:get, "/commerce/emails/export", EmailTextsExportController, :show,
       private: %{accepts: :any}}
    ]
  end

  def routes(:api) do
    for {verb, path, action} <- [
          {:get, "/commerce/emails/order/:key", :order},
          {:get, "/commerce/emails/pay/:key", :pay},
          {:post, "/commerce/emails/pay/:key", :go_to_pay},
          {:get, "/commerce/emails/stop/:key", :stop},
          {:post, "/commerce/emails/stop/:key", :stopped},
          {:get, "/commerce/back-in-stock/confirm/:key", :confirm},
          {:post, "/commerce/back-in-stock/confirm/:key", :confirmed}
        ],
        do: {verb, path, MailController, action, private: %{accepts: :any}}
  end

  def routes(_type), do: []

  @impl true
  def words, do: Words.all()

  @impl true
  def topics, do: ["emails"]

  @impl true
  def menu do
    [
      %{
        key: "commerce.emails",
        label: gettext_noop("Emails"),
        path: "/admin/dashboard/commerce/emails",
        module: Emails.Index,
        parent: "commerce.storefront",
        order: 20,
        permissions: ["admin:dashboard:commerce:storefront"]
      }
    ]
  end

  @impl true
  def settings do
    [
      Settings.define("commerce.emails.test_address", :string,
        default: "",
        max: 320,
        permission: @permission,
        validate: &address?/1,
        label: gettext_noop("The emails of test orders go to"),
        description:
          gettext_noop(
            "While it is empty they go to nobody. The buyer of a test order gets none."
          )
      ),
      Settings.define("commerce.notices.order", :boolean,
        default: true,
        permission: @permission,
        label: gettext_noop("A new order"),
        description: gettext_noop("To the people who may see the orders.")
      ),
      Settings.define("commerce.notices.stock", :boolean,
        default: true,
        permission: @permission,
        label: gettext_noop("A product runs low"),
        description: gettext_noop("When stock falls under the line set on its page.")
      )
    ]
  end

  defp address?(""), do: true
  defp address?(address), do: address =~ ~r/\A[^\s@]+@[^\s@]+\.[^\s@]+\z/
end
