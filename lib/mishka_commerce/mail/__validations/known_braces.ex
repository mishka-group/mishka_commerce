# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Validations.KnownBraces do
  @moduledoc """
  Says at the field which word in braces the email does not know, and which it does, while somebody types it. A brace that is still open is not
  spoken of here: `MishkaCommerce.Mail.Templates.write/3` refuses it when it is saved.
  """

  use Ash.Resource.Validation

  alias Ash.Changeset
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Mail.{Braces, Kind, Templates}

  @impl true
  def validate(changeset, _opts, %{actor: actor}) do
    with "" <> key <- Changeset.get_attribute(changeset, :email),
         {:ok, "" <> site_id} <- FormStore.of(changeset.tenant, actor),
         {:ok, kind} <- Kind.fetch(key, site_id) do
      Templates.checked(kind, closed(changeset), site_id)
    else
      _no_email -> :ok
    end
  end

  defp closed(changeset) do
    for field <- [:heading, :text], into: %{} do
      used = Braces.used(Changeset.get_attribute(changeset, field) || "")
      {field, Enum.map_join(used, &"{#{&1}}")}
    end
  end
end
