# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Secret do
  @moduledoc """
  A secret somebody just typed, on its way from the form to the row that seals it
  (`MishkaCommerce.Resources.Changes.SealSecrets`). It is wrapped so it cannot be written by accident: in a
  log, a crash report or an error it reads `#MishkaCommerce.Helpers.Secret<...>`, and putting it in a text or
  in JSON raises.
  """

  @derive {Inspect, only: []}
  @enforce_keys [:text]
  defstruct [:text]

  @type t :: %__MODULE__{text: String.t()}

  @doc "`text` wrapped."
  @spec new(String.t()) :: t()
  def new(text) when is_binary(text), do: %__MODULE__{text: text}

  @doc "The text of a wrapped secret, for the one who seals or checks it."
  @spec reveal(t()) :: String.t()
  def reveal(%__MODULE__{text: text}), do: text
end
