# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.EndWaiting do
  @moduledoc """
  Ends the calls of a `MishkaCommerce.Extend.Webhook` that still wait, once it is off: turned on again an hour later, it is not
  told of the hour before.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Extend.WebhookDelivery

  require Ash.Query

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn _changeset, webhook ->
      with false <- webhook.on, :ok <- ended(webhook) do
        {:ok, webhook}
      else
        true -> {:ok, webhook}
        {:error, error} -> {:error, error}
      end
    end)
  end

  defp ended(%{id: id, site_id: site_id}) do
    WebhookDelivery
    |> Ash.Query.filter(webhook_id == ^id and site_id == ^site_id and state == :waiting)
    |> Ash.bulk_update(:system_give_up, %{failure: :off},
      tenant: site_id,
      authorize?: false,
      strategy: [:atomic],
      return_errors?: true
    )
    |> case do
      %Ash.BulkResult{status: :success} -> :ok
      %Ash.BulkResult{errors: errors} -> {:error, errors}
    end
  end
end
