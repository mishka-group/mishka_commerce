# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.SaveTestAddress do
  @moduledoc "Writes `MishkaCommerce.Mail.TestAddressForm` into the setting of the store."

  use Ash.Resource.ManualCreate

  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Settings

  @key "commerce.emails.test_address"

  @impl true
  def create(changeset, _opts, %{actor: actor}) when is_map(actor) do
    {:ok, asked} = Ash.Changeset.apply_attributes(changeset)

    with {:ok, site_id} when is_binary(site_id) <- FormStore.of(changeset.tenant, actor),
         {:ok, _saved} <- Settings.put(actor, @key, asked.address || "", site_id) do
      {:ok, asked}
    else
      {:error, error} -> {:error, error}
      _no_store_of_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  def create(_changeset, _opts, _context), do: {:error, Ash.Error.Forbidden.exception([])}
end
