# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Telling do
  @moduledoc """
  Opens a call (`MishkaCommerce.Extend.WebhookDelivery`) for each webhook of the store that listens to what happened. The call itself
  is a job's. One webhook has one call for one happening, however often that is handed over, and one that cannot be opened keeps no
  other waiting.
  """

  @behaviour MishkaCommerce.Extend.Happening

  alias Ash.Changeset
  alias MishkaCommerce.Extend.{Happening, WebhookDelivery}
  alias MishkaCommerce.Failure

  @impl true
  def waits?(event, site_id), do: MishkaCommerce.webhooks_listening!(event, scope(site_id)) != []

  @impl true
  def happened(%Happening{event: event, site_id: site_id} = happening) do
    opened =
      for %{id: webhook_id} <- MishkaCommerce.webhooks_listening!(event, scope(site_id)),
          do: Failure.guarded(__MODULE__, :open, [webhook_id, happening])

    if Enum.all?(opened, &match?({:ok, _call}, &1)), do: :ok, else: :error
  end

  @doc "Opens the call of `happening` to one webhook."
  @spec open(String.t(), Happening.t()) :: WebhookDelivery.t()
  def open(webhook_id, %Happening{site_id: site_id} = happening) do
    about =
      happening
      |> Map.take([:event, :record_id, :called, :facts])
      |> Map.merge(%{
        webhook_id: webhook_id,
        happening_id: happening.id,
        happened_at: happening.inserted_at
      })

    WebhookDelivery
    |> Changeset.for_create(:system_open, about, scope(site_id))
    |> Ash.create!(return_skipped_upsert?: true)
  end

  defp scope(site_id), do: [tenant: site_id, authorize?: false]
end
