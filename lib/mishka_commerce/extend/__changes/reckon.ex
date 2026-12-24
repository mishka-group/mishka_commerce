# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.Reckon do
  @moduledoc """
  Turns a `MishkaCommerce.Extend.Webhook` off once 20 calls in a row were lost, each after its five tries within a day: nobody is
  listening there, and every further call takes the place of another store's. Who may keep the webhooks of the store is told in the same
  transaction, with the host and never the whole address.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCmsCore.Notify
  alias MishkaCommerce.{Failure, Permissions}

  @most 20
  @told "commerce:webhook:turned_off"
  @page "/admin/dashboard/commerce/developers"

  @doc "How many lost calls in a row turn a webhook off."
  @spec most() :: pos_integer()
  def most, do: @most

  @impl true
  def change(changeset, _opts, _context), do: Changeset.after_action(changeset, &judged/2)

  defp judged(_changeset, %{on: true, lost_in_a_row: lost, site_id: site_id} = webhook)
       when lost >= @most do
    webhook
    |> Changeset.for_update(:system_turn_off, %{}, tenant: site_id, authorize?: false)
    |> Ash.update!()
    |> tell()

    {:ok, webhook}
  end

  defp judged(_changeset, webhook), do: {:ok, webhook}

  defp tell(%{id: id, site_id: site_id} = webhook) do
    news = %{
      type: @told,
      title: gettext_noop("A webhook does not answer and was turned off"),
      body: URI.parse(webhook.secret_url).host,
      severity: :warn,
      link: @page,
      source: "mishka_commerce"
    }

    case Notify.deliver(news,
           tenant_permissions: Permissions.names(:developer),
           site_id: site_id,
           dedup_key: "#{@told}:#{id}"
         ) do
      {:error, error} -> Failure.log("telling that a webhook was turned off", :error, error, [])
      _told -> :ok
    end
  end
end
