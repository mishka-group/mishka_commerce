# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Offers.CodeWords do
  @moduledoc "What the form of the many codes says and asks (`MishkaCommerce.Offers.CodesForm`)."

  use Gettext, backend: MishkaCmsCore.Gettext

  @doc "Whether these are the first codes of the discount, so the prefix is asked for."
  @spec first?(map()) :: boolean()
  def first?(state), do: not more?(state)

  @doc "Whether the discount has codes of this sort already."
  @spec more?(map()) :: boolean()
  def more?(%{defaults: %{made: made}}) when is_integer(made), do: made > 0
  def more?(_state), do: false

  @doc "How many there are already."
  @spec made(map()) :: String.t()
  def made(%{defaults: %{made: made, batch: prefix}}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} code that starts with {$prefix}- is made already.}}\n* {{{$count} codes that start with {$prefix}- are made already.}}",
      count: made,
      prefix: prefix
    )
  end

  def made(_state), do: ""

  @doc "What becomes of them."
  @spec file(map()) :: String.t()
  def file(_state),
    do: gettext("They export as one file, with a column for who got each code.")

  @doc "The form's `before_save`: the discount is the one the page handed, whatever was sent."
  @spec put(map(), map()) :: map()
  def put(%{"form" => values} = params, %{defaults: %{discount_id: id}}),
    do: %{params | "form" => Map.put(values, "discount_id", id)}

  def put(params, _state), do: params
end
