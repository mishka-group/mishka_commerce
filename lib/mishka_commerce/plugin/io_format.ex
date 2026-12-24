# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.IoFormat do
  @moduledoc """
  A plugin that writes and reads a kind of file, for every list a store takes out or brings in (`commerce:io:formats`):

      defmodule MyShop.TabFile do
        use MishkaCommerce.Plugin.IoFormat,
          key: "my_shop.tab_file",
          label: "Text with tabs",
          summary: "One line a row, a tab between the cells.",
          extension: "tsv",
          content_type: "text/tab-separated-values"

        @impl true
        def row(_columns, cells, _index), do: [Enum.map_intersperse(cells, "\t", &to_string/1), "\n"]
      end

  It is offered on the form of every list, with the built-in CSV and JSON (`MishkaCommerce.Io.Formats.Csv`, `.Json`).

  ## Writing

  A file is `open/1`, then `row/3` for each row, then `close/1`. The rows come in parts, each in a call of its own that may run on
  another server after a stop, so **keep nothing between two calls**: `index` says which row it is, from 0. A cell is a text, a whole
  number or nil. **Make a text safe in your format**: it may hold any letter, and one that starts with `=` is run by a spreadsheet.

  ## Reading

  A format with `read/1` can be imported too. It is given the file in pieces, cut anywhere, and answers a stream, so a file of any
  size is never held whole:

    * `{line, %{"price" => "28.00"}}` for a row, with the number a person finds it by and each cell as a text, `""` for an empty one;
    * `{line, {:wrong, sentence}}` for a row that cannot be read. The rest of the file goes on;
    * `{line, {:stop, sentence}}` when the file cannot be read any further. Nothing of it is brought in.

  What `row/3` wrote, `read/1` gives back unchanged: `MishkaCommerce.Test.IoFormatCase` proves it.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  @typedoc "What a cell is when it is written."
  @type cell :: String.t() | integer() | nil

  @typedoc "What a file has at a line."
  @type found :: {pos_integer(), %{String.t() => String.t()} | {:wrong | :stop, String.t()}}

  guardedstruct using: {__MODULE__, :joins} do
    field :extension, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z0-9]{2,5}$)",
      doc: "Of the file, such as `csv`. A file that is brought in is known by it."

    field :content_type, String.t(),
      enforce: true,
      derives: "validate(string, not_empty)",
      doc: "The file is always UTF-8."

    callback :row,
             [columns :: [String.t()], cells :: [cell()], index :: non_neg_integer()],
             iodata(), doc: "A row as the file has it, its cells in the order of the columns."

    callback :open, [columns :: [String.t()]], iodata(),
      doc: "What comes before the first row.",
      optional: true

    callback :close, [columns :: [String.t()]], iodata(),
      doc: "What comes after the last.",
      optional: true

    callback :read, [pieces :: Enumerable.t()], Enumerable.t(),
      doc: "The rows of a file, as a stream. A format without it is for exports alone.",
      optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.io_formats()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
