# Import and export: a guide of the area

Read this before you change `lib/mishka_commerce/io/`. Why it is so: ADR
[0110](../adr/0110-an-import-writes-a-record-and-its-place-together.md) for the runs,
[0111](../adr/0111-a-file-is-kept-in-parts-and-opened-by-who-asked.md) for the files,
[0112](../adr/0112-a-cell-that-looks-like-a-formula-gets-a-mark-that-comes-off.md) for the cells.

## Where things are

| What | Where |
|---|---|
| a run, its states and its jobs | `io/run.ex`; what a person may ask for `__changes/asked.ex` |
| the work: taking a run, its lock, giving up | `io/running.ex`; out `io/exporting.ex`; in `io/importing.ex` |
| the lists | `io/lists.ex`, and one module a list in `io/maps/` (`MishkaCommerce.Io.Mapping`) |
| what a cell is, and whether it changed | `io/cells.ex`, `io/same.ex`; the custom fields `io/own_fields.ex`; an address of a picture `io/pictures.ex` |
| the file | `io/files.ex`, `io/file_part.ex`; the download `controllers/io_file_controller.ex` |
| the formats and the sources | `io/formats.ex`, `io/formats/`, `io/sources.ex`; the contracts `plugin/io_format.ex`, `plugin/io_source.ex` |
| a page of a list | `MishkaCommerceWeb.Shared.IoPage`: three lines; the form `store/io_request.ex` |
| the pages of the runs | `live/admin/dashboard/io/`, `live/admin/dashboard/io_run/` |
| test verbs | `MishkaCommerce.Test.Io`, `IoFormatCase`, `IoSourceCase` |

## A new list

1. A module in `io/maps/` with `key/0` (the name of the page), `label/0`, `permissions/0` (those of the page), `columns/1`, `find_by/0`,
   `query/1` and `rows/2`. With `find/2` and `write/3` it can be brought in too.
2. A line in `Lists`, in the order an empty store takes them in.
3. `IoPage.attach/2`, `IoPage.button/1` and `IoPage.window/1` on the page.
4. A test that takes rows out and brings them back: nothing may change (`same`).

## What must stay true

1. **A map writes through the actions of the pages**, with `scope.opts`: the person's own rights, never the system's.
2. What went out comes back unchanged and writes nothing. `Same.changed/3` compares a cell with what the record would write now.
3. A column that is not in the file is left alone. An empty cell clears.
4. A sentence of a problem names what was typed and what would be right. It is never an error of Ash.
5. An address in a file is only opened through the core's `SafeFetch` (`Pictures`, `Files.bring/2`), and before the transaction of its row:
   a map names the addresses of its rows (`addresses/2`), so no slow server holds a lock.
6. Nothing of a row goes into a log, an event or telemetry.
7. Memory does not grow with the file: no `Enum.to_list/1` of its rows. `later` keeps the numbers of the records that wait, not the rows.

## Measured

On 2026-12-24, on a Mac that built other things beside it (load 12 to 31), in the test build with a database of its own.

| Run | Rows | Took | Memory |
|---|---|---|---|
| customers out | 100,000, to the end | 31.4 s | the node 440 MB in the first quarter, 442 MB in the last |
| new customers in | 10,000, to the end | 721 s, 14 rows a second | the node 428 MB in the first quarter, 442 MB in the last; the process of the run at most 33 MB, and 5 MB with 1,000 rows |
| customers in again, one in a hundred changed | stopped at 16,754 of a file of 100,000 | 911 s, 18 rows a second | the node as the system counts it: 462 MB at row 5,444, 511 MB at 10,616, 466 MB at 16,754 |
| new products in | 1,000, to the end | 136 s, 7 rows a second | the node 407 MB in the first quarter, 409 MB in the last |

An import of 100,000 rows was not run to its end. A look at 200 rows of each says where the time goes:

| A row | Whole | In the database |
|---|---|---|
| a new product | 101 ms | 16 ms, 31 queries |
| a new customer | 37 ms | 9 ms, 19 queries |
| a customer that is as it was | 15 ms | 3.5 ms, 7 queries |

So a new product is the slowest, and the time is spent in the actions around the queries and not in the database. Its fields are read five times.
