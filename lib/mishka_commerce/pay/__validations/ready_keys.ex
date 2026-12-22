# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Validations.ReadyKeys do
  @moduledoc """
  A connection takes payments only with a set of keys it holds: turning it on, or going from test to live, asks
  for the secret key of that set, saved already or in the same save, and readable. A provider that needs no
  keys (`MishkaCommerce.Pay.Keys.needed?/1`) has no test set, so it is always live.
  """

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Pay.Keys

  @impl true
  def validate(changeset, _opts, _context) do
    provider = Changeset.get_attribute(changeset, :provider)
    mode = Changeset.get_attribute(changeset, :mode)

    case {is_binary(provider) and Keys.needed?(provider), mode} do
      {true, mode} -> held(changeset, mode)
      {false, :live} -> :ok
      {false, _test} -> {:error, field: :mode, message: no_test()}
    end
  end

  defp held(changeset, mode) do
    attribute = attribute(mode)
    typed = changeset |> Changeset.get_attribute(attribute) |> secret()
    kept = changeset.data |> Map.get(attribute) |> secret()

    case ready?(typed) or (typed == :untouched and ready?(kept)) do
      true -> :ok
      false -> {:error, field: attribute, message: missing(mode)}
    end
  end

  defp attribute(:live), do: :live_keys
  defp attribute(_test), do: :test_keys

  # An empty box keeps the saved key, and nil takes it away.
  defp secret(%{} = keys) do
    case Map.get(keys, "secret_key", Map.get(keys, :secret_key, "")) do
      "" -> :untouched
      value -> value
    end
  end

  defp secret(_none), do: :untouched

  defp ready?(%Secret{} = secret), do: Secret.reveal(secret) != ""
  defp ready?(text) when is_binary(text), do: true
  defp ready?(_nothing), do: false

  defp missing(:live), do: dgettext("errors", "Save the live secret key first.")
  defp missing(_test), do: dgettext("errors", "Save the test secret key first.")

  defp no_test, do: dgettext("errors", "This provider has no test mode.")
end
