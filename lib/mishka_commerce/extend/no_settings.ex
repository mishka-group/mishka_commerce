# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.NoSettings do
  @moduledoc """
  The settings of a plugin that has none, in the shape a guarded_struct answers: what the form is made of while nobody knows
  which plugin it is for.
  """

  @doc "No field."
  @spec __fields__() :: []
  def __fields__, do: []

  @doc "None is needed."
  @spec enforce_keys() :: []
  def enforce_keys, do: []

  @doc "Nothing to keep."
  @spec builder(map()) :: {:ok, map()}
  def builder(_nothing), do: {:ok, %{}}
end
