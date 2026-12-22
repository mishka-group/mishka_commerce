# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Validations.InstalledProvider do
  @moduledoc "The provider is one mishka_pay has installed (`MishkaPay.Provider.installed/1`)."

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  @impl true
  def validate(changeset, _opts, _context) do
    with id when is_binary(id) <- Ash.Changeset.get_attribute(changeset, :provider),
         {:ok, _provider} <- MishkaPay.Provider.installed(id) do
      :ok
    else
      _unknown ->
        {:error, field: :provider, message: dgettext("errors", "This provider is not installed.")}
    end
  end
end
