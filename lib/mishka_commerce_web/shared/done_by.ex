# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.DoneBy do
  @moduledoc "The words for who did a thing (`MishkaCommerce.Resources.Calculations.DoneBy`), in the reader's language."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Resources.Calculations

  @doc "Who it was, on its own: a name, or \"A colleague\"."
  @spec who(Calculations.DoneBy.t() | :system | nil) :: String.t() | nil
  def who(name) when is_binary(name), do: name
  def who(:colleague), do: gettext("A colleague")
  def who(:platform), do: gettext("The platform's team")
  def who(:system), do: gettext("The system")
  def who(nil), do: nil

  @doc "Who it was by: \"By Mara Voss\"."
  @spec by(Calculations.DoneBy.t() | :system | nil) :: String.t() | nil
  def by(name) when is_binary(name), do: gettext("By {$name}", name: name)
  def by(:colleague), do: gettext("By a colleague")
  def by(:platform), do: gettext("By the platform's team")
  def by(:system), do: gettext("By the system")
  def by(nil), do: nil
end
