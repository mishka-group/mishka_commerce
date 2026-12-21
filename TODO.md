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

## Settings

- The store's currency is shown and not changed: changing it with orders in the store needs the
  currency lane (2.4, #39).
