# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.Options do
  @moduledoc """
  The `options` of a field as its type reads them while it is drawn. Gervaz reads `fn state -> options end`
  for `parse_params/2`, and leaves it to a type's own `render/2`.
  """

  @doc "The options of `field` in the form `state`: a list as it is, or what the function returns."
  @spec read(map(), map()) :: list()
  def read(%{options: options}, state) when is_function(options, 1), do: options.(state)
  def read(%{options: options}, _state) when is_function(options, 0), do: options.()
  def read(%{options: options}, _state) when is_list(options), do: options
  def read(_field, _state), do: []

  @doc "What the form was last sent for `name`, beside its fields: the search of a list, the part of it shown."
  @spec asked(map(), String.t()) :: String.t()
  def asked(%{form: %{params: %{} = params}}, name) do
    case params do
      %{^name => text} when is_binary(text) -> String.slice(text, 0, 80)
      _not_asked -> ""
    end
  end

  def asked(_state, _name), do: ""
end
