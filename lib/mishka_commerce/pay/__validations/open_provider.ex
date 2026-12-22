# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Validations.OpenProvider do
  @moduledoc "A way to pay is offered only while the store's connection with its provider is on."

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Pay.Connection
  alias MishkaPay.Provider

  @impl true
  def validate(%{data: way}, _opts, _context) do
    opts = [action: :of_provider, tenant: way.site_id, authorize?: false]

    case Ash.read_one(
           Ash.Query.for_read(Connection, :of_provider, %{provider: way.provider}),
           opts
         ) do
      {:ok, %{state: :on}} -> :ok
      _off_or_none -> {:error, field: :offered, message: closed(way.provider)}
    end
  end

  defp closed(provider) do
    dgettext("errors", "{$provider} is not connected. Connect it first.",
      provider: Provider.label_of(provider)
    )
  end
end
