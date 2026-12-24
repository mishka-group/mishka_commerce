# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.FormRefusal do
  @moduledoc """
  What a form without a row answers when the record behind it refused: the same sentences, on the fields of the form.

      FormRefusal.of(error, %{pieces: :units}, :units)
  """

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerceWeb.Shared.Refusal

  @doc "The errors of the form for `error`: `fields` names the field of the form for one of the record, `other` is for the rest."
  @spec of(Exception.t() | String.t(), map(), atom()) :: Exception.t() | [Exception.t()]
  def of("" <> sentence, _fields, other),
    do: InvalidAttribute.exception(field: other, message: sentence)

  def of(%{errors: errors}, fields, other) do
    for error <- errors do
      asked = Map.get(error, :field) || error |> Map.get(:fields) |> List.wrap() |> List.first()

      InvalidAttribute.exception(
        field: Map.get(fields, asked, other),
        message: said(error),
        vars: Map.get(error, :vars, [])
      )
    end
  end

  defp said(%{message: "" <> sentence}), do: sentence
  defp said(error), do: Refusal.sentence(error)
end
