# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Validations.FittingKeys do
  @moduledoc """
  The keys typed for a provider are of the set they are saved in: a live key is refused among the test keys and
  the reverse, so a test sale never moves real money. It asks the provider by the way the key is written, which
  it says for the ones that tell (`MishkaCommerce.Pay.Keys.key_set_of/3`).

  What one key looks like is said by the struct they are kept in (`MishkaCommerce.Pay.Keys.struct_of/1`). No message
  holds what was typed.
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
    typed = Map.new(keys, fn {name, value} -> {to_string(name), text(value)} end)

    case Keys.struct_of(provider).builder(typed) do
      {:ok, _keys} ->
        Enum.find_value(typed, &other(provider, attribute, key_set, &1))

      {:error, _which} ->
        refused(attribute, dgettext("errors", "A key is one line with no spaces."))
    end
  end

  defp other(provider, attribute, key_set, {name, text}) do
    if text != nil and Keys.key_set_of(provider, name, text) not in [nil, key_set],
      do: refused(attribute, other_set(key_set))
  end

  defp text(%Secret{} = secret), do: secret |> Secret.reveal() |> text()
  defp text(""), do: nil
  defp text(typed), do: typed

  defp other_set(:test),
    do: dgettext("errors", "This is a live key. Put it with the live keys.")

  defp other_set(:live),
    do: dgettext("errors", "This is a test key. Put it with the test keys.")

  defp refused(attribute, message), do: {:error, field: attribute, message: message}
end
