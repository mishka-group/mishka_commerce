# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Validations.Reaches do
  @moduledoc "That a store that delivers near its shop says to whom, and asks an amount its currency allows."

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Delivery.Kinds

  @code ~r/\A[A-Z0-9][A-Z0-9 -]{1,9}\z/
  @most 60

  @impl true
  def validate(changeset, _opts, _context) do
    with :ok <- area(Changeset.get_attribute(changeset, :by), changeset), do: amounts(changeset)
  end

  defp area(:distance, changeset) do
    if Changeset.get_attribute(changeset, :distance),
      do: :ok,
      else: {:error, field: :distance, message: dgettext_noop("errors", "is required")}
  end

  defp area(_postcode, changeset) do
    codes = Changeset.get_attribute(changeset, :postcodes)

    cond do
      codes in [nil, []] ->
        wrong(dgettext_noop("errors", "Write at least one postcode."))

      length(codes) > @most ->
        wrong(dgettext_noop("errors", "At most 60 postcodes. Use a distance for a larger area."))

      code = Enum.find(codes, &(not Regex.match?(@code, &1))) ->
        wrong(
          dgettext_noop(
            "errors",
            "%{code} is no postcode. One has 2 to 10 letters, digits, spaces or hyphens."
          ),
          code: code
        )

      true ->
        :ok
    end
  end

  defp amounts(changeset) do
    currency = Changeset.get_attribute(changeset, :currency)

    [price_minor: :price, from_minor: :cart]
    |> Enum.find(fn {field, what} ->
      is_binary(currency) and
        Changeset.get_attribute(changeset, field) > Kinds.most(what, currency)
    end)
    |> case do
      nil ->
        :ok

      {field, _what} ->
        {:error,
         field: field, message: dgettext_noop("errors", "This is more than a delivery can cost.")}
    end
  end

  defp wrong(message, vars \\ []),
    do: {:error, InvalidAttribute.exception(field: :postcodes, message: message, vars: vars)}
end
