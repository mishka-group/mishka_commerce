# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Area do
  @moduledoc """
  The mail area: the emails a store sends (`MishkaCommerce.Mail`), the admin page Emails, and what is behind their links
  (`MishkaCommerce.Mail.LinkPages`).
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
      Hooks.Page.Source,
      Hooks.Page.Records,
      Hooks.Page.Seo,
      Hooks.Page.Head,
      Hooks.Page.Headers,
      Hooks.Page.Preview,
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
    opened =
      for {path, kind} <- [
            {"/commerce/emails/order/:token", :order},
            {"/commerce/emails/pay/:token", :pay},
            {"/commerce/emails/stop/:token", :stop},
            {"/commerce/back-in-stock/confirm/:token", :confirm}
          ],
          do: {:get, path, MailController, :open, private: %{accepts: :any, commerce_link: kind}}

    pressed =
      for {path, action} <- [
            {"/commerce/emails/pay/:token", :go_to_pay},
            {"/commerce/emails/return/:token", :asks_back},
            {"/commerce/emails/stop/:token", :stopped},
            {"/commerce/back-in-stock/confirm/:token", :confirmed}
          ],
          do: {:post, path, MailController, action, private: %{accepts: :any}}

    opened ++ pressed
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
