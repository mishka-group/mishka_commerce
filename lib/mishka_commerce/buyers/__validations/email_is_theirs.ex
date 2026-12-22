# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Validations.EmailIsTheirs do
  @moduledoc """
  The email of a customer with an account is their account's: they proved it, and they change it there. The
  staff changes a guest's alone.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset

  @impl true
  def validate(%{data: %{user_id: user_id}} = changeset, _opts, _context) do
    case is_binary(user_id) and Changeset.changing_attribute?(changeset, :email) do
      true ->
        {:error,
         field: :email,
         message: dgettext_noop("errors", "is the one they sign in with, and theirs to change")}

      false ->
        :ok
    end
  end
end
