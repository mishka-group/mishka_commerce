# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Io do
  @moduledoc """
  Takes the rows of a list out and brings them in, for a test that is a pipe (`MishkaCommerce.Test.World`), as the person of the world
  and through the same run a page starts, done at once:

      csv = world |> exported("products", columns: ["id", "price"])
      run = world |> imported("products", String.replace(csv, "28.00", "30.00"))
      assert %{updated: 1, wrong: 0} = run
  """

  import MishkaCommerce.Test.World

  alias MishkaCommerce.Io.{Files, Formats, Problem, Running}
  alias MishkaCommerce.Test.World

  require Ash.Query

  @doc "The text of the file of `list`, with what the run is asked for in `facts`."
  @spec exported(World.t(), String.t(), keyword()) :: String.t()
  def exported(world, list, facts \\ []) do
    run = world |> start(Map.merge(%{task: :export, list: list}, Map.new(facts))) |> work(world)
    %{state: :done} = run
    text(run)
  end

  @doc "The run that brought `text` in, or tried to with `try: true`. New products are live unless `as_drafts: true`."
  @spec imported(World.t(), String.t(), String.t(), keyword()) :: struct()
  def imported(world, list, text, facts \\ []),
    do: world |> import_waiting(list, text, facts) |> work(world)

  @doc "The same run, asked for and not done yet."
  # sobelow_skip ["Traversal.FileModule"]
  @spec import_waiting(World.t(), String.t(), String.t(), keyword()) :: struct()
  def import_waiting(world, list, text, facts \\ []) do
    {:ok, path} = Plug.Upload.random_file("commerce_io_test")
    File.write!(path, text)

    asked = %{task: :import, list: list, path: path, file_name: "rows.csv", as_drafts: false}
    start(world, Map.merge(asked, Map.new(facts)))
  end

  @doc "The text of the file of a run that is done."
  @spec text(struct()) :: String.t()
  def text(run), do: run |> Files.stream(:out) |> Enum.join()

  @doc "The rows of a CSV text, each a map by the name of its column."
  @spec rows(String.t()) :: [map()]
  def rows(text) do
    [text] |> Formats.Csv.read() |> Enum.map(fn {_line, %{} = cells} -> cells end)
  end

  @doc "The problems of a run, `{line, column, sentence}` in the order of its file."
  @spec problems(struct(), World.t()) :: [{pos_integer(), String.t() | nil, String.t()}]
  def problems(%{id: id}, world) do
    Problem
    |> Ash.Query.filter(run_id == ^id)
    |> Ash.Query.sort(line: :asc)
    |> Ash.read!(as(world))
    |> Enum.map(&{&1.line, &1.column, &1.words})
  end

  @doc "Does the run, as its job would, and answers it as it is then."
  @spec work(struct(), World.t()) :: struct()
  def work(run, world) do
    :ok = Running.go(run)
    MishkaCommerce.get_run!(run.id, as(world))
  end

  defp start(world, facts), do: MishkaCommerce.start_run!(facts, as(world))
end
