# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.ProductKind.Part do
  @moduledoc """
  One thing a buyer got, as data the order's page and its mail each draw their own way.

  A `:link` is opened and a `:code` copied. A `:text` is read.
  """

  use GuardedStruct

  guardedstruct do
    field :type, atom(), enforce: true, derives: "validate(enum=Atom[link::code::text])"
    field :label, String.t(), enforce: true, doc: "What it is, in the buyer's language."
    field :value, String.t(), enforce: true, doc: "The address, the code or the text."
    field :note, String.t(), doc: "A line under it, such as how long it works."
  end
end
