# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.SaveSender do
  @moduledoc "Writes `MishkaCommerce.Mail.SenderForm` into the core's mailer of the store."

  use Ash.Resource.ManualCreate

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Mail.Sender

  @impl true
  def create(changeset, _opts, %{actor: actor}) when is_map(actor) do
    {:ok, asked} = Ash.Changeset.apply_attributes(changeset)

    with {:ok, site_id} when is_binary(site_id) <- FormStore.of(changeset.tenant, actor),
         before = Sender.own(site_id),
         :ok <- Sender.put(actor, site_id, Map.take(asked, [:name, :address, :reply])) do
      {:ok, %{asked | before: before}}
    else
      {:error, error} -> {:error, error}
      _no_store_of_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  def create(_changeset, _opts, _context), do: {:error, Ash.Error.Forbidden.exception([])}
end
