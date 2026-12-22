# What is still a placeholder or a known gap

The admin pages follow the design (`develop/mishka_commerce_design/site`) and their issues (#23 to #69).
Where Commerce does not store the data yet, a page shows a placeholder value. Every placeholder has a
`# TODO:` in the code, and a line here. Delete the line when the page reads real data, with the
placeholder and its `# TODO:`, in the same commit.

A known gap (something a page cannot do yet, written in a doc, a guide or a code comment) has a line here
with its GitHub issue, under its page. Delete the line and every mention of the gap in the same commit
that fixes it. Done work is never kept here as a ticked line. Planned work is not a gap: it lives in the
issues.

Find the placeholders in code with:

```bash
grep -rn "# TODO" lib
```

## Overview

- "Check and repair" opens the core's modal, which draws with a kit's modal: the button comes with the
  shop's kit (lane 4.3, #7). Until then the same checks are in the CMS's own "check and repair" window.

- Against the design, for lane 5.4: the subtitle "All of {store} on one page..."; the header's "Store details"
  button; the "Needs you" line and its "all clear" pill; the empty state in the middle with its 36 px tick; the
  "Settings" button is 32 px high on a phone and should be 44.

## Emails

- The row that is open beside the list has no lilac ground: a table template is not told what the page has
  open (#3).

## Import and export

- An import takes a link to a file. Choosing a file on this computer comes with the Io lane, and so does the
  run itself: the form hands over an `IoRequest` and nothing reads it yet.

## Settings

- The card's picture is the shop icon for every store. The design has a mark of the store's own, which no
  store has yet.

- The store's currency is shown and not changed: changing it with orders in the store needs the
  currency lane (2.4, #39).
