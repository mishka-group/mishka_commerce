# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.Begins do
  @moduledoc """
  A rule of a collection to test and to copy from: how the name begins, in any language. It is the smallest whole
  `MishkaCommerce.Plugin.CollectionRule`.
  """

  use MishkaCommerce.Plugin.CollectionRule,
    key: "test.begins",
    label: "Begins",
    summary: "Products whose name begins with some letters."

  import Ash.Expr

  @impl true
  def asks(_site_id), do: %{kind: :text, ops: [{"with", "with"}]}

  @impl true
  def holds("with", letters, _site_id),
    do: expr(exists(texts, string_starts_with(name, ^letters)))
end
