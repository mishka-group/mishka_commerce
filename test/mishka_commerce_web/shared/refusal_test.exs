# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.RefusalTest do
  use ExUnit.Case, async: true

  alias Ash.Error.Changes.{InvalidAttribute, InvalidChanges, StaleRecord}
  alias Ash.Error.Invalid
  alias MishkaCommerce.Catalogue.Product
  alias MishkaCommerceWeb.Shared.Refusal

  @again "This could not be saved. Try again."

  test "a plugin's own words are said as it wrote them" do
    refusal = InvalidChanges.exception(message: "Not on {Sundays}")
    assert Refusal.sentence(%Invalid{errors: [refusal]}) =~ "Not on {Sundays}"
  end

  test "a field's refusal is said, with the numbers in it" do
    wrong = InvalidAttribute.exception(field: :sku, message: "has over %{max}", vars: [max: 40])
    assert Refusal.sentence(%Invalid{errors: [wrong]}, Product) =~ "has over 40"
  end

  test "what is for the log is not said" do
    gone = StaleRecord.exception(resource: Product)
    assert Refusal.sentence(%Invalid{errors: [gone]}) == @again
    assert Refusal.sentence({:error, "postgres://user:secret@host"}) == @again
  end
end
