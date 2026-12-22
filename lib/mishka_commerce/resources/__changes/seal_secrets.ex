# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.SealSecrets do
  @moduledoc """
  Keeps the secrets of a record sealed, and keeps the old one when a form sends its box back empty. On every
  action a form with a secret saves with:

      change {SealSecrets, attribute: :token}
      change {SealSecrets, attribute: :settings, struct: MyPlugin.Settings}

  With `struct`, the attribute is a map made by `MishkaCommerceWeb.FieldTypes.StructFields`, and its secrets
  are the struct's. In it a secret that is not there stays as it is, one that is `nil` is removed.

  Without `struct`, the attribute is the secret itself, and an empty one stays as it is. Removing it is an
  action of its own, which does not take this change:

      update :forget_token do
        change set_attribute(:token, nil)
      end

  The row holds what `MishkaCmsCore.Settings.seal/2` makes of a secret, and `open/1` gives the text back to
  the one who uses it. The attribute is `sensitive? true`, so the record's own words (`inspect/1`) and the
  event log leave it out.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerceWeb.FieldTypes.StructFields

  @purpose "mishka_commerce secret"

  @doc "A sealed secret, opened. `nil` when there is none or the server's key changed since."
  @spec open(String.t() | nil) :: String.t() | nil
  def open(sealed), do: Settings.open(sealed, @purpose)

  @impl true
  def change(changeset, opts, _context) do
    attribute = opts[:attribute]
    old = Map.get(changeset.data, attribute)

    case {Changeset.fetch_change(changeset, attribute), opts[:struct]} do
      {:error, _struct} -> changeset
      {{:ok, nil}, nil} when is_nil(old) -> changeset
      {{:ok, nil}, nil} -> Changeset.clear_change(changeset, attribute)
      {{:ok, _new}, struct} -> Changeset.before_action(changeset, &put(&1, attribute, struct))
    end
  end

  defp put(changeset, attribute, nil) do
    sealed = changeset |> Changeset.get_attribute(attribute) |> seal()
    Changeset.force_change_attribute(changeset, attribute, sealed)
  end

  defp put(changeset, attribute, struct) do
    old = Map.get(changeset.data, attribute) || %{}
    new = Changeset.get_attribute(changeset, attribute) || %{}
    sealed = Enum.reduce(StructFields.secrets(struct), new, &kept(&1, &2, old))
    Changeset.force_change_attribute(changeset, attribute, sealed)
  end

  defp kept(name, new, old) do
    case {new, old} do
      {%{^name => nil}, _old} -> Map.delete(new, name)
      {%{^name => secret}, _old} -> Map.put(new, name, seal(secret))
      {_not_typed, %{^name => sealed}} -> Map.put(new, name, sealed)
      {_not_typed, _none} -> new
    end
  end

  defp seal(%Secret{} = secret), do: secret |> Secret.reveal() |> seal()
  defp seal(text), do: Settings.seal(text, @purpose)
end
