# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Mapping do
  @moduledoc """
  How the records of one list become the rows of a file and the rows become records again. Each list has one module,
  `MishkaCommerce.Io.Maps.<List>`, and nothing else of Commerce knows of files.

  ## Out

  `query/1` is the read of the page, as the person who asked. The run narrows it by the filters of the page or by the ticked rows, and
  goes through it by the id. `rows/2` makes the cells: one row a record, or several, such as a product with a row a variant.

  ## In

  Rows that follow each other and have the same `key/2` are one record. `find/2` looks for the record they are about, and `write/3` makes
  it or changes it with the cells that differ. So a file that comes back as it went out changes nothing, and **a column that is not in
  the file is left alone, while an empty cell clears**. A map without `write/3` is for exports alone.

  Everything is read and written with `scope.opts`, the options of the person: a map never has more rights than the page has.
  """

  @typedoc """
  A column. `kind` is what its cells are, so `28` and `28.00` are the same price: `:text`, `:number`, `:yes_no`, or `:read_only` for
  one that is written into the file and never read from it.
  """
  @type column :: %{name: String.t(), label: String.t(), kind: kind()}
  @type kind :: :text | :number | :yes_no | :read_only

  @typedoc "What a run works with. `memo` is a table of its own for what is looked up again and again."
  @type scope :: %{
          run: struct(),
          site_id: String.t(),
          user: map(),
          opts: keyword(),
          try?: boolean(),
          last?: boolean(),
          columns: [column()],
          memo: :ets.table()
        }

  @typedoc "A row of the file: its line and its cells by the name of their column."
  @type row :: %{line: pos_integer(), cells: %{String.t() => String.t()}}

  @typedoc "What is wrong: the line, the column when it is one, and a sentence."
  @type problem :: {pos_integer(), String.t() | nil, String.t()}

  @typedoc """
  What became of a record. `:later` asks to be given it again once every other row was read, since it names one that is not there yet;
  `{:later, :done}` that it was written, but for such a part. `:same` says there was nothing to change.
  """
  @type written :: {:ok, :done | :same | :later | {:later, :done}} | {:error, [problem()]}

  @doc "The name of the list, which is that of its page."
  @callback key() :: String.t()

  @doc "What a person calls the list."
  @callback label() :: String.t()

  @doc "The permissions of its page. One of them is enough."
  @callback permissions() :: [String.t()]

  @doc "The columns a file of the store may have. With no store, those every store has."
  @callback columns(site_id :: String.t() | nil) :: [column()]

  @doc "What a row can be found by beside its id, `{label, column}`."
  @callback find_by() :: [{String.t(), String.t()}]

  @doc "The records of the list, as the page reads them."
  @callback query(scope()) :: Ash.Query.t()

  @doc "The rows of each record, as cells by the name of their column. A cell left out is empty."
  @callback rows([struct()], scope()) :: [[%{String.t() => String.t() | integer() | nil}]]

  @doc "What the rows of one record have alike, or nil for a row that stands alone."
  @callback key(cells :: map(), scope()) :: term()

  @doc "The record the rows are about, or nil for a new one."
  @callback find([row(), ...], scope()) :: {:ok, struct() | nil} | {:error, [problem()]}

  @doc "Makes the record, or changes the one that was found with the cells that differ."
  @callback write([row(), ...], struct() | nil, scope()) :: written()

  @doc "What of a row another row may name, kept before the first row is written, so a try knows what the file has."
  @callback names(cells :: map()) :: [term()]

  @doc """
  The addresses of the files the rows name. The run fetches them before the transaction of the record opens
  (`MishkaCommerce.Io.Pictures`), so nothing waits for another server with a row locked.
  """
  @callback addresses([row(), ...], scope()) :: [String.t()]

  @optional_callbacks find: 2, write: 3, names: 1, key: 2, addresses: 2

  @doc "A column, a text when no `kind` is given."
  @spec column(String.t(), String.t(), kind()) :: column()
  def column(name, label, kind \\ :text), do: %{name: name, label: label, kind: kind}

  @doc "Remembers what `fun` answers under `key` for as long as the run works."
  @spec once(scope(), term(), (-> answer)) :: answer when answer: term()
  def once(%{memo: memo}, key, fun) do
    case :ets.lookup(memo, key) do
      [{^key, answer}] ->
        answer

      [] ->
        answer = fun.()
        :ets.insert(memo, {key, answer})
        answer
    end
  end

  @doc "Keeps the lines of the variants a record is saved with, in their order, for a refusal that names one by its place."
  @spec keep_lines(scope(), [pos_integer()]) :: true
  def keep_lines(%{memo: memo}, lines), do: :ets.insert(memo, {:lines, lines})

  @doc "Those lines."
  @spec lines(scope()) :: [pos_integer()]
  def lines(%{memo: memo}), do: :ets.lookup_element(memo, :lines, 2, [])

  @doc "Whether the file itself has a row that is called `name` (`c:names/1`)."
  @spec in_file?(scope(), term()) :: boolean()
  def in_file?(%{memo: memo}, name), do: :ets.member(memo, {:named, name})

  @doc "The options a record of the run's store is read with by the system."
  @spec system(%{:site_id => String.t(), optional(atom()) => term()}) :: keyword()
  def system(%{site_id: site_id}), do: [tenant: site_id, authorize?: false]
end
