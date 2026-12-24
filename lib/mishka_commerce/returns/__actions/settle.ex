# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Actions.Settle do
  @moduledoc "Settles a return (`MishkaCommerce.Returns.Settling`), and says in a sentence why it did not work."

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Returns.Settling

  @impl true
  def run(%{tenant: site_id, arguments: %{return_id: id}}, _opts, %{actor: actor}) do
    with {:error, "" <> sentence} <- Settling.settle(id, site_id, actor),
         do: {:error, InvalidChanges.exception(fields: [:state], message: sentence)}
  end
end
