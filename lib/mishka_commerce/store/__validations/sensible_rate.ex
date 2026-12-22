# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Validations.SensibleRate do
  @moduledoc """
  A rate a store can show prices with (`MishkaCommerce.Store.ShownCurrency`):

    * for a currency that is not the store's own;
    * above zero and at most a million (the attribute itself takes eight decimals);
    * not more than three times off what a plugin of the store says it is, when one does. That is a slip of the
      finger, such as a rate the wrong way round.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Helpers.Currencies
  alias MishkaCommerce.Store.Helpers.Rates

  @impl true
  def validate(%{tenant: site_id} = changeset, _opts, _context) when is_binary(site_id) do
    code = Changeset.get_attribute(changeset, :code)
    rate = Changeset.get_attribute(changeset, :rate)

    case MishkaCommerce.public_store_profile!(tenant: site_id, not_found_error?: false) do
      nil ->
        refused(:code, dgettext_noop("errors", "This site is not a store yet."))

      %{currency: ^code} ->
        refused(:code, dgettext_noop("errors", "The store charges in it already."))

      %{currency: base} ->
        sensible(code, rate, base, site_id)
    end
  end

  def validate(_changeset, _opts, _context), do: :ok

  defp sensible(code, %Decimal{} = rate, base, site_id) when is_binary(code) do
    cond do
      not Currencies.known?(code) ->
        refused(:code, dgettext_noop("errors", "This is no currency we know."))

      not Rates.rate?(rate) ->
        refused(:rate, dgettext_noop("errors", "A rate is more than 0 and at most 1,000,000."))

      true ->
        near(rate, base |> Rates.given(site_id) |> Map.get(code))
    end
  end

  defp sensible(_code, _rate, _base, _site_id), do: :ok

  defp near(_rate, nil), do: :ok

  defp near(rate, %{rate: given}) do
    case Rates.far?(rate, given) do
      false ->
        :ok

      true ->
        refused(
          :rate,
          dgettext_noop(
            "errors",
            "This is more than three times off the last rate of the provider, {$rate}. Check the number."
          ),
          rate: Decimal.to_string(Decimal.normalize(given), :normal)
        )
    end
  end

  defp refused(field, message, vars \\ []),
    do: {:error, InvalidAttribute.exception(field: field, message: message, vars: vars)}
end
