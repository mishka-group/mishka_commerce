# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Page.Records do
  @moduledoc """
  Names the pages behind the links of an email on `runtime:page:records`, for a page's "This page shows each". It gives no example
  of one: its key is somebody's.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "runtime:page:records", initial: %{priority: 61}

  @impl true
  def call(%{records: records} = state) when is_list(records),
    do: {:reply, %{state | records: records ++ kinds()}}

  def call(state), do: {:reply, state}

  defp kinds do
    for {id, label} <- [
          {"commerce:order_link", gettext("An order, from a link in an email")},
          {"commerce:pay_link", gettext("Paying an order, from a link in an email")},
          {"commerce:stop_link", gettext("Stopping the emails")},
          {"commerce:back_in_stock_link", gettext("Saying yes to a back in stock email")}
        ],
        do: %{id: id, group: gettext("Commerce"), label: label, captures: ["token"], samples: []}
  end
end
