# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.NoHandMarkupTest do
  use ExUnit.Case, async: true

  @moduledoc """
  A list, a form and a field of Commerce are mishka_gervaz's. A page or a component writes no `<table>`,
  `<form>` or field of its own: a template draws the list, and the UI adapter the fields.
  """

  @web "lib/mishka_commerce_web/"
  @templates ~w(templates/ form_templates/ field_types/)
  @adapter ["ui_adapter.ex", "ui_adapter/"]

  @fields ~w(<input <select <textarea)
  @lists ~w(<table <tr <td <th <form <.form <.simple_form <.input phx-submit phx-change)

  @doc false
  def faults(path, source) do
    refused =
      cond do
        String.starts_with?(path, @adapter) -> []
        String.starts_with?(path, @templates) -> @fields
        true -> @fields ++ @lists
      end

    for {line, number} <- source |> String.split("\n") |> Enum.with_index(1),
        tag <- refused,
        line =~ ~r/#{Regex.escape(tag)}(?![\w-])/,
        do: "#{path}:#{number} #{tag}"
  end

  test "no page or component writes a table, a form or a field by hand" do
    paths = Path.wildcard(@web <> "**/*.{ex,heex}")
    assert paths != []

    assert Enum.flat_map(paths, &faults(Path.relative_to(&1, @web), File.read!(&1))) == []
  end

  test "each kind of file is held to its own rule" do
    assert faults("live/order.ex", "a\n<table class=\"x\">") == ["live/order.ex:2 <table"]
    assert faults("components.ex", "<input") == ["components.ex:1 <input"]
    assert faults("live/order.ex", "<.form for={@form}>") == ["live/order.ex:1 <.form"]
    assert faults("live/order.ex", "<div phx-change=\"x\">") == ["live/order.ex:1 phx-change"]

    assert faults("templates/rows.ex", "<form id=\"x\">\n<select>") == [
             "templates/rows.ex:2 <select"
           ]

    assert faults("ui_adapter/pieces.ex", "<input><select>") == []
    assert faults("components.ex", "<thead_note>, <tracking>") == []
  end
end
