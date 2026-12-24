# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Actions.TakeBackAnother do
  @moduledoc "Cancels the order that sends another one (`MishkaCommerce.Returns.Another`)."

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Returns.Another

  @impl true
  def run(%{tenant: site_id, arguments: %{return_id: id}}, _opts, %{actor: actor}) do
    with {:error, "" <> sentence} <- Another.take_back(id, site_id, actor: actor),
         do: {:error, InvalidChanges.exception(fields: [:state], message: sentence)}
  end
end
