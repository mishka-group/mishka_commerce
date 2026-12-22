# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.StructFieldsTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Samples.Settings
  alias MishkaCommerceWeb.FieldTypes.StructFields

  @good %{
    "url" => " https://a.test ",
    "api_key" => "k-123",
    "days" => "5",
    "loud" => "true",
    "every" => "week",
    "tags" => "red\r\n\r\n blue"
  }

  defp parse(value, options \\ [], more \\ %{}) do
    options = Keyword.merge([struct: Settings], options)
    StructFields.parse_params(value, Map.merge(%{options: options}, more))
  end

  test "each field is one control, its kind, limits and words read from the struct" do
    keys = Map.new(StructFields.keys(struct: Settings), &{&1.name, &1})

    assert %{kind: :text, label: "Address", help: "Where to send.", required: true} = keys["url"]
    assert %{kind: :secret, label: "Api Key"} = keys["api_key"]
    assert %{kind: :whole, unit: "days", least: 1, most: 60, default: 3} = keys["days"]
    assert %{kind: :switch} = keys["loud"]

    assert %{kind: :choice, choices: [{"Every day", "day"}, {"Every week", "week"}]} =
             keys["every"]

    assert %{kind: :lines} = keys["tags"]
  end

  test "what was typed becomes the struct's own values, and reads the same again" do
    kept = parse(@good)

    assert %{"url" => "https://a.test", "days" => 5, "loud" => true, "tags" => ["red", "blue"]} =
             kept

    assert parse(kept) == kept
    assert StructFields.validate(kept, %{}) == {:ok, kept}
  end

  test "each mistake is said under its own field in plain words, and nothing typed is lost" do
    typed = %{@good | "url" => "", "days" => "99", "every" => "never"}
    refused = parse(typed)

    assert {:error, _sentence} = StructFields.validate(refused, %{})
    assert %{"url" => url, "days" => days} = refused["problems"]
    assert url == "Fill this in."
    assert days =~ "or less"
    assert refused["days"] == "99"
    assert refused["api_key"] == "k-123"

    assert %{"problems" => %{"days" => "Type a number in digits."}} =
             parse(%{@good | "days" => "many"})

    for {_field, sentence} <- refused["problems"], do: refute(sentence =~ "_")
  end

  test "a box nobody has come to yet is no mistake, until the save" do
    blank = %{"url" => "", "api_key" => ""}

    refute is_map_key(parse(blank, [], %{keep_blank: true}), "problems")
    assert %{"problems" => %{"url" => _, "api_key" => _}} = parse(blank)
  end

  test "a kept secret left empty is not in the value, so the old one stays" do
    kept = parse(%{@good | "api_key" => ""}, saved: [:api_key])

    refute is_map_key(kept, "api_key")
    refute is_map_key(kept, "problems")
    assert %{"api_key" => "new"} = parse(%{@good | "api_key" => "new"}, saved: [:api_key])
  end

  test "whatever is sent, nothing unknown is taken and nothing raises" do
    for hostile <- [nil, "x", [], %{"url" => %{}, "days" => [], "tags" => %{}, "loud" => %{}}],
        do: assert(%{"problems" => _} = parse(hostile))

    refute is_map_key(parse(Map.put(@good, "admin", "true")), "admin")
  end

  test "read out, a secret is only set" do
    said = StructFields.shown(parse(@good), %{options: [struct: Settings]}, %{})

    assert said =~ "Address: https://a.test"
    assert said =~ "Set, not shown"
    refute said =~ "k-123"
  end
end
