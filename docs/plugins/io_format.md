# A format of files

Joins `commerce:io:formats` with the contract `MishkaCommerce.Plugin.IoFormat`.

A plugin that writes and reads a kind of file, for every list a store takes out or brings in.

## What you say of it

Beside `key`, `label`, `summary` and [what every plugin may say](README.md#what-every-plugin-says):

| Option | Needed | What it is |
|---|---|---|
| `extension:` | yes | Of the file, such as `csv`. A file that is brought in is known by it. |
| `content_type:` | yes | The file is always UTF-8. |

## What you write

| Callback | Needed | What it does |
|---|---|---|
| `close/1` | if you like | What comes after the last. |
| `open/1` | if you like | What comes before the first row. |
| `read/1` | if you like | The rows of a file, as a stream. A format without it is for exports alone. |
| `row/3` | yes | A row as the file has it, its cells in the order of the columns. |

## An example, and its test

A whole one is in [kinds.md](../../usage-rules/kinds.md#a-format-of-files). `MishkaCommerce.Test.IoFormatCase` proves yours in one line.
