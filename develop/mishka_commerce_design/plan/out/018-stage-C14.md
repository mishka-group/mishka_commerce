Stage C14: import, export and bringing a shop over
---
Part of #1. Needs #5, #9, #12. What every page shares: #3.

## Goal
Every kind of record goes in and out, and a shop comes over from another platform.

## Steps
- [ ] One import and export form on every page: rows, format (CSV, Excel, JSON as the API gives it), columns, keep the ids; an import with a dry run that says what would change.
- [ ] Long runs as AshOban jobs, listed in Activity, with a notice when they end and the file as a download.
- [ ] Formats and targets as a plugin point, so an ERP connector is a plugin.
- [ ] Bringing a shop over is the plugin Mishka Migration: products, photos, customers, orders as history, codes, redirects from the old addresses; passwords never come over.
- [ ] Events: `commerce:io:formats`, `commerce:io:sources`, `commerce:io:before_import`.

## Done when
- [ ] An export of products imported into an empty store gives the same catalogue.
- [ ] A dry run changes nothing and says what would change, row by row for the problems.
- [ ] A test plugin adds a format and it shows on every page's form.
