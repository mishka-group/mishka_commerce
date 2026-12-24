# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Telling do
  @moduledoc """
  Hears every notice of Commerce and opens a call (`MishkaCommerce.Extend.WebhookDelivery`) for each webhook of the store that
  listens to what it says to the outside (`MishkaCommerce.Extend.Outward`). The call itself is a job's.
  """

  alias MishkaCommerce.Extend.{Outward, WebhookDelivery}

  @doc "Opens the calls of one notice (`c:MishkaCommerce.Area.listeners/0`)."
  @spec heard(String.t(), map(), String.t()) :: :ok
  def heard(notice, payload, site_id) do
    scope = [tenant: site_id, authorize?: false]

    for {event, record_id, called} <- Outward.of(notice, payload),
        %{id: webhook_id} <- MishkaCommerce.webhooks_listening!(event, scope) do
      facts = %{webhook_id: webhook_id, event: event, record_id: record_id, called: called}
      WebhookDelivery |> Ash.Changeset.for_create(:system_open, facts, scope) |> Ash.create!()
    end

    :ok
  end
end
