# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginDocsTest do
  use ExUnit.Case, async: true

  @moduledoc "Holds `docs/plugins/` against the code: a name, an option or a callback that is missing there, or gone here, fails."

  alias MishkaCommerce.{Events, Slot}
  alias MishkaCommerce.Extend.{Outward, Points}

  @root "docs/plugins"
  @of_every ~w(key label summary plugin on_by_default priority settings always_on maker mark)a

  defp page(name), do: File.read!(Path.join(@root, name <> ".md"))

  defp contracts do
    kinds =
      for file <- Path.wildcard("lib/mishka_commerce/plugin/*.ex"),
          name = Path.basename(file, ".ex"),
          name not in ~w(base condition),
          do: {name, Module.concat(MishkaCommerce.Plugin, Macro.camelize(name))}

    [{"slot", Slot} | kinds]
  end

  defp rows(text, pattern) do
    for [_line, name | cells] <- Regex.scan(pattern, text), do: {name, cells}
  end

  test "the table has every name once, with its words and whether it runs" do
    rows =
      rows(page("events"), ~r/^\| `(commerce:[a-z_:]+)` \| (now|not yet) \| (.+?) \| (.+?) \|$/m)

    assert Enum.sort(Enum.map(rows, &elem(&1, 0))) == Enum.sort(Points.all())

    for {name, [status, _words, last]} <- rows do
      assert status == if(Points.now?(name), do: "now", else: "not yet"), name

      case Points.sort(name) do
        :question -> for key <- Events.changes(name), do: assert(last =~ "`#{key}`", name)
        :notice -> for out <- Outward.heard_as(name), do: assert(last =~ "`#{out}`", name)
        _place_or_list -> :ok
      end
    end
  end

  test "each contract has a page, on the list, with its options and callbacks and no other" do
    assert Enum.sort(["README", "events" | Enum.map(contracts(), &elem(&1, 0))]) ==
             "#{@root}/*.md"
             |> Path.wildcard()
             |> Enum.map(&Path.basename(&1, ".md"))
             |> Enum.sort()

    for {name, contract} <- contracts() do
      text = page(name)
      assert page("README") =~ "(#{name}.md)", name
      assert text =~ "`#{inspect(contract)}`", name

      options =
        for %{name: field} <- contract.__fields__(), field not in @of_every, do: "#{field}"

      assert Enum.sort(keys(rows(text, ~r/^\| `(\w+):` \| (.*) \|$/m))) == Enum.sort(options)

      callbacks =
        for {callback, arity} <- contract.behaviour_info(:callbacks),
            callback != :info,
            do: "#{callback}/#{arity}"

      assert Enum.sort(keys(rows(text, ~r/^\| `([\w?!]+\/\d)` \| (.*) \|$/m))) ==
               Enum.sort(callbacks)

      if function_exported?(contract, :event, 0), do: assert(text =~ "`#{contract.event()}`")
    end
  end

  test "a name runs in the pages when the usage rules say it does" do
    rules = Enum.map_join(~w(events places kinds), "\n", &File.read!("usage-rules/#{&1}.md"))
    said = Map.new(rows(rules, ~r/^\| `(commerce:[a-z_:]+)` \| (now|not yet) \|/m))
    for name <- Points.all(), do: assert(Points.now?(name) == (said[name] == ["now"]), name)
  end

  test "what every plugin may say is there" do
    assert Enum.sort(keys(rows(page("README"), ~r/^\| `(\w+):` \| (.*) \|$/m))) ==
             Enum.sort(Enum.map(@of_every, &to_string/1))

    fields = Enum.map(MishkaCommerce.Plugin.Notice.__fields__(), & &1.name)
    assert @of_every -- fields == []
    assert fields -- [:on | @of_every] == []
  end

  defp keys(rows), do: Enum.map(rows, &elem(&1, 0))
end
