# One folder per area, and shared files that only fold what areas give

Up to four builders work at once, and an extension normally keeps one domain file, one plugin list,
one routes file and one menu. We give each area (catalogue, stock, orders and so on) its own folder
with a Spark fragment of the domain and an `Area` module (`plugins/0`, `routes/1`, `menu/0`,
`settings/0`, `topics/0`, `samples/0`), and the shared files only fold `MishkaCommerce.Areas`. A
block one area adds to another area's record page is a page part in its own folder. So no lane edits a
file another lane owns.

## Consequences

Resource modules are `MishkaCommerce.<Area>.<Resource>`, one level deeper than the blog's
`resources/` folder. The `__changes`, `__validations` and the other double-underscore folders sit
inside the area.
