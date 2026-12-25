# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.AgentFilesTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Holds the files for agents against the repo: what is written is reachable, points somewhere, and says what the code
  does. A page that goes stale fails here, by its name.
  """

  alias MishkaCommerce.{Areas, Events}

  @index "docs/INDEX.md"
  @adrs "docs/adr/README.md"
  @kinds Path.wildcard("lib/mishka_commerce/plugin/*.ex") --
           ["lib/mishka_commerce/plugin/base.ex", "lib/mishka_commerce/plugin/condition.ex"]

  # The plan names files that are to come, a handoff those of its day, and the skill those of any repo, so only their
  # links are followed.
  @elsewhere ~r"^(docs/(plan|handoffs)|\.claude)/"
  @roots ~w(docs/ usage-rules/ .claude/ lib/ test/ dev/ develop/ config/)

  # Where a word of ours may stand. `develop/` is the design as it was made and keeps its own sources (`TODO.md`).
  @written ~w(*.md .claude/**/*.md .github/**/* config/** dev/** docs/** lib/** test/** usage-rules/**)

  # Put together here, so this file does not hold it.
  @private Regex.compile!(Enum.join(["file", "seller"], "[ _-]?"), "i")

  @examples ~w(
    test/support/my_shop/*.ex
    test/usage_rules/*.exs
    lib/mishka_commerce/test/kinds/*.ex
    test/mishka_commerce/test/kinds/*.exs
  )

  # What names an event without asking, telling or drawing it.
  @names_only ~w(
    lib/mishka_commerce/extend/health.ex
    lib/mishka_commerce/extend/points.ex
    lib/mishka_commerce/events.ex
    lib/mishka_commerce/hooks/notices.ex
    lib/mishka_commerce/plugin.ex
    lib/mishka_commerce/plugin_run.ex
    lib/mishka_commerce_web/slots.ex
  )

  test "every page under docs/ is reachable from the index" do
    assert files(["docs/**"]) -- reached([@index], []) == []
  end

  test "each decision has a number of its own and is in the list" do
    adrs = "docs/adr/[0-9]*.md" |> Path.wildcard() |> Enum.map(&Path.basename/1)

    assert twice(Enum.map(adrs, &String.slice(&1, 0, 4))) == []
    assert adrs -- links(@adrs) == []
  end

  test "a link or a path in the files for agents points at something" do
    pages =
      files([
        "*.md",
        "docs/**/*.md",
        "usage-rules/*.md",
        ".claude/skills/{mishka-*,verify}/**/*.md"
      ])

    assert for(page <- pages, link <- links(page), not there?(page, link), do: {page, link}) == []

    assert for(
             page <- pages,
             not (page =~ @elsewhere),
             path <- paths(File.read!(page)),
             not File.exists?(path),
             do: {page, path}
           ) ==
             []
  end

  test "each page of the principles is short enough to be read and has its line" do
    assert long_principles() == []
    assert unnamed_principles() == []
  end

  test "an area with code has its guide" do
    built =
      for area <- Areas.all(),
          name = area |> Module.split() |> Enum.at(1) |> Macro.underscore(),
          File.ls!("lib/mishka_commerce/#{name}") -- ["area.ex", "domain.ex"] != [],
          do: "docs/agents/#{name}.md"

    assert built != []
    assert Enum.reject(built, &File.exists?/1) == []
  end

  test "the usage rules name every event, and say of each whether it runs" do
    rows = Map.new(rows("events") ++ rows("places") ++ rows("kinds"), &{hd(&1), &1})
    names = Events.places() ++ Events.lists() ++ Events.questions() ++ Events.notices()

    assert names -- Map.keys(rows) == []
    assert Map.keys(rows) -- names == []

    running = running()

    assert for(
             name <- names,
             said = Enum.at(rows[name], 1),
             said != status(name in running),
             do: {name, said}
           ) ==
             []

    assert for(
             name <- Events.questions(),
             said = keys(Enum.at(rows[name], 3)),
             said != Events.changes(name),
             do: {name, said}
           ) ==
             []

    pages = Enum.map_join(files(["usage-rules/*.md"]), &File.read!/1)
    assert Enum.reject(Events.all(), &String.contains?(pages, &1)) == []
  end

  test "each contract a plugin uses has an example in the usage rules" do
    examples =
      ["usage-rules.md", "usage-rules/*.md"] |> files() |> Enum.flat_map(&blocks/1) |> Enum.join()

    assert for(
             kind <- @kinds,
             name = module(kind),
             not String.contains?(examples, "use #{name},"),
             do: name
           ) == []
  end

  test "each example in the usage rules is code a test runs, and each of that code is shown" do
    code = @examples |> files() |> Map.new(&{&1, flat(File.read!(&1))})
    shown = ["usage-rules.md", "usage-rules/*.md"] |> files() |> Enum.flat_map(&blocks/1)

    assert Enum.reject(shown, fn block ->
             Enum.any?(code, fn {_file, text} -> text =~ flat(block) end)
           end) == []

    assert for(
             {"test/" <> _ = file, text} <- code,
             not (file =~ "/kinds/"),
             not Enum.any?(shown, &(text =~ flat(&1))),
             do: file
           ) ==
             []
  end

  test "the package carries the usage rules" do
    assert ["usage-rules.md", "usage-rules"] -- Mix.Project.config()[:package][:files] == []
  end

  test "every agent is led to AGENTS.md, and it stays short with each hard rule in its place" do
    led = ~w(CLAUDE.md GEMINI.md .cursorrules .github/copilot-instructions.md)

    assert Enum.reject(led, &says?(&1, "AGENTS.md")) == []
    assert Enum.take(hard_rules(), 30) == Enum.to_list(1..30)
    assert lines("AGENTS.md") <= 300
  end

  test "the usage rules of the dependencies are a list of their own, each once" do
    names = listed("dependency-rules.md")

    assert names != []
    assert twice(names) == []
    assert listed("AGENTS.md") == []
  end

  test "who reviews and who tries a change has a page" do
    pages = ~w(REVIEW.md .claude/skills/verify/SKILL.md)

    assert Enum.reject(pages, &there?("AGENTS.md", &1)) == []
    assert Enum.reject(pages, &says?("AGENTS.md", &1)) == []
  end

  test "the hook refuses the git commands that lose work, and leaves the others" do
    lost = [
      "git push --force origin master",
      "git push -f",
      "git push --force-with-lease",
      "git push origin +master",
      "git reset --hard HEAD~1",
      "git clean -fd",
      "git branch -D topic",
      "git checkout .",
      "git restore ."
    ]

    assert for(command <- lost, hook(command) != 2, do: command) == []

    kept = [
      "git status",
      "git commit -m done",
      "git fetch origin",
      "git switch -c topic",
      "mix test"
    ]

    assert for(command <- kept, hook(command) != 0, do: command) == []
  end

  test "no private package is named" do
    assert for(
             file <- files(@written),
             file =~ @private or File.read!(file) =~ @private,
             do: file
           ) == []
  end

  test "the checks see what they are for" do
    assert paths("`docs/INDEX.md`, `lib/<area>/x.ex`, `mishka_pay/lib/a.ex`, `lib/gone.ex:12`") ==
             ["docs/INDEX.md", "lib/gone.ex"]

    assert found("[a](docs/a.md#top) [b](https://x.y/z.md) ![c](c.png)") == ["docs/a.md", "c.png"]
    refute there?(@index, "gone.md")
    assert twice(~w(0001 0002 0002)) == ["0002"]

    assert named(~S|
             @moduledoc "It asks commerce:order:before_place"
             def run, do: PluginRun.tell(Events.order_paid(), %{}, "commerce:order:side")
             |) == ["commerce:order:paid", "commerce:order:side"]

    assert Enum.join(["the File", "Seller"], "-") =~ @private
  end

  defp principles, do: Path.wildcard("docs/principles/*.md") -- ["docs/principles/README.md"]

  defp long_principles do
    for page <- principles(), page |> File.read!() |> String.split() |> length() > 600, do: page
  end

  defp unnamed_principles do
    index = File.read!("docs/principles/README.md")
    for page <- principles(), not String.contains?(index, "](#{Path.basename(page)})"), do: page
  end

  defp says?(file, words), do: file |> File.read!() |> String.contains?(words)
  defp lines(file), do: file |> File.stream!() |> Enum.count()

  defp hard_rules do
    [_before, rules] = "AGENTS.md" |> File.read!() |> String.split("\n## Hard rules\n")
    for [_all, number] <- Regex.scan(~r/^(\d+)\. \*\*/m, rules), do: String.to_integer(number)
  end

  # What `mix usage_rules.sync` wrote in a file, by package.
  defp listed(file),
    do:
      for(
        [_all, name] <- Regex.scan(~r/^<!-- (\S+)-start -->$/m, File.read!(file)),
        name != "usage-rules",
        do: name
      )

  defp hook(command) do
    script =
      ~S(jq -n --arg command "$1" '{tool_input: {command: $command}}' | .claude/hooks/block-dangerous-git.sh)

    {_said, status} = System.cmd("bash", ["-c", script, "hook", command], stderr_to_stdout: true)
    status
  end

  defp files(patterns) do
    patterns
    |> Enum.flat_map(&Path.wildcard(&1, match_dot: true))
    |> Enum.uniq()
    |> Enum.filter(&File.regular?/1)
  end

  defp reached([], seen), do: seen

  defp reached([page | rest], seen) do
    if page in seen, do: reached(rest, seen), else: reached(next(page) ++ rest, [page | seen])
  end

  defp next(page) do
    case Path.extname(page) do
      ".md" -> page |> links() |> Enum.map(&target(page, &1)) |> Enum.filter(&File.regular?/1)
      _another -> []
    end
  end

  defp links(page), do: page |> File.read!() |> found()

  defp found(text) do
    for [_all, link] <- Regex.scan(~r/\]\(([^)\s]+)\)/, without_code(text)),
        not (link =~ ~r"^(https?:|mailto:|#)"),
        do: link |> String.split("#") |> hd()
  end

  defp without_code(text), do: String.replace(text, ~r/^ *```.*?^ *```/ms, "")

  # A folder is its README.
  defp target(page, link) do
    path = page |> Path.dirname() |> Path.join(link) |> Path.expand() |> Path.relative_to_cwd()
    if File.dir?(path), do: Path.join(path, "README.md"), else: path
  end

  # The rules of a package that is a checkout beside this one are not in `deps/`, and its last release may not have a
  # page yet that the checkout has.
  defp there?(page, link) do
    path = page |> Path.dirname() |> Path.join(link) |> Path.expand() |> Path.relative_to_cwd()

    case Path.split(path) do
      ["deps", package | _rest] ->
        File.exists?(path) or beside_or_released?(package)

      _ours ->
        File.exists?(path)
    end
  end

  defp beside_or_released?(package) do
    folder = Path.join("deps", package)
    ours? = package =~ ~r/^(mishka_.+|guarded_struct)$/

    not File.dir?(folder) or (ours? and File.exists?(Path.join(folder, ".hex")))
  end

  defp paths(text) do
    for [_all, path] <- Regex.scan(~r/`([^`\s<>*{}…]+)`/u, without_code(text)),
        String.starts_with?(path, @roots),
        do: String.replace(path, ~r/:\d.*$/, "")
  end

  defp twice(list), do: Enum.uniq(list -- Enum.uniq(list))

  defp rows(page) do
    for "| `commerce:" <> _ = line <-
          "usage-rules/#{page}.md" |> File.read!() |> String.split("\n"),
        [name | cells] = line |> String.split("|", trim: true) |> Enum.map(&String.trim/1),
        do: [String.trim(name, "`") | cells]
  end

  defp status(true), do: "now"
  defp status(false), do: "not yet"

  defp keys(cell),
    do: for([_all, key] <- Regex.scan(~r/`(\w+)`/, cell), do: String.to_existing_atom(key))

  # A list runs once it has a contract; the rest once the code names it to ask, tell or draw it.
  defp running do
    lists =
      for kind <- @kinds,
          name = Code.ensure_loaded!(Module.concat([module(kind)])),
          function_exported?(name, :event, 0),
          do: name.event()

    code =
      ["lib/**/*.ex", "lib/**/*.heex"]
      |> files()
      |> Enum.reject(&(&1 in @names_only or &1 =~ ~r"^lib/mishka_commerce/(test|plugin)/"))

    lists ++ Enum.flat_map(code, &(&1 |> File.read!() |> read(Path.extname(&1))))
  end

  defp read(text, ".ex"), do: named(text)
  defp read(text, ".heex"), do: words(text)

  defp named(text) do
    {_ast, names} = text |> Code.string_to_quoted!() |> Macro.prewalk([], &name/2)
    Enum.reverse(names)
  end

  defp name({:@, _, [{doc, _, _}]}, names) when doc in [:moduledoc, :doc, :typedoc],
    do: {nil, names}

  defp name({{:., _, [{:__aliases__, _, path}, function]}, _, []} = call, names) do
    case List.last(path) do
      :Events -> {call, words("Events.#{function}()") ++ names}
      _another -> {call, names}
    end
  end

  defp name(text, names) when is_binary(text), do: {text, words(text) ++ names}
  defp name(other, names), do: {other, names}

  defp words(text) do
    for [found] <- Regex.scan(~r/commerce:[a-z_]+:[a-z_]+|Events\.[a-z_]+\(\)/, text),
        name = full(found),
        name in Events.all(),
        do: name
  end

  defp full("Events." <> function) do
    wanted = String.trim_trailing(function, "()")

    Enum.find(
      Events.all(),
      &(&1 |> String.replace_prefix("commerce:", "") |> String.replace(":", "_") == wanted)
    )
  end

  defp full(name), do: name

  defp module(file) do
    [_all, name] = Regex.run(~r/^defmodule (\S+) do/m, File.read!(file))
    name
  end

  defp blocks(page),
    do: for([_all, code] <- Regex.scan(~r/^```elixir\n(.*?)^```/ms, File.read!(page)), do: code)

  defp flat(code),
    do: code |> String.split("\n") |> Enum.map_join("\n", &String.trim/1) |> String.trim()
end
