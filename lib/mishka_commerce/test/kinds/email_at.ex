# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.EmailAt do
  @moduledoc """
  A field of a segment to test and to copy from: whose email is at a company. It is the smallest whole
  `MishkaCommerce.Plugin.SegmentField`.
  """

  use MishkaCommerce.Plugin.SegmentField,
    key: "test.email_at",
    label: "Email at",
    summary: "Buyers whose email is at one company."

  import Ash.Expr

  @impl true
  def asks(_site_id), do: %{kind: :text, ops: [{"is at", "at"}]}

  @impl true
  def holds("at", company, _site_id) do
    ending = "@" <> String.downcase(company)
    expr(contains(email_is, ^ending))
  end
end
