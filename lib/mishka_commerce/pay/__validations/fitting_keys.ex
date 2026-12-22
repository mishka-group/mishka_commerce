# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Validations.FittingKeys do
  @moduledoc """
  The keys typed for a provider are of the set they are saved in: a live key is refused among the test keys and
  the reverse, so a test sale never moves real money. It asks the provider by the way the key is written, which
  it says for the ones that tell (`MishkaCommerce.Pay.Keys.key_set_of/3`).

  A key has to be a single line of at most 500 characters. No message holds what was typed.
  """

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Pay.Keys

  @sets [test_keys: :test, live_keys: :live]

  @impl true
  def validate(changeset, _opts, _context) do
    provider = Changeset.get_attribute(changeset, :provider)

    Enum.find_value(@sets, :ok, fn {attribute, key_set} ->
      case Changeset.fetch_change(changeset, attribute) do
        {:ok, %{} = keys} -> wrong(provider, attribute, key_set, keys)
        _untouched -> nil
      end
    end)
  end

  defp wrong(provider, attribute, key_set, keys) do
    Enum.find_value(keys, fn {name, value} ->
      text = text(value)

      cond do
        text == nil ->
          nil

        String.length(text) > 500 or String.trim(text) =~ ~r/\s/ ->
          refused(attribute, dgettext("errors", "A key is one line with no spaces."))

        Keys.key_set_of(provider, to_string(name), text) not in [nil, key_set] ->
          refused(attribute, other_set(key_set))

        true ->
          nil
      end
    end)
  end

  defp text(%Secret{} = secret), do: secret |> Secret.reveal() |> text()
  defp text(text) when is_binary(text) and text != "", do: text
  defp text(_nothing), do: nil

  defp other_set(:test),
    do: dgettext("errors", "This is a live key. Put it with the live keys.")

  defp other_set(:live),
    do: dgettext("errors", "This is a test key. Put it with the test keys.")

  defp refused(attribute, message), do: {:error, field: attribute, message: message}
end
