# A place on a page is a core page part; a list a plugin adds to is a plugin kind

The plan names every point a plugin fills `commerce:<page>:<place>` (#3), while the core already draws
parts of a page through `MishkaCmsCoreWeb.Live.Admin.PageParts` on the one event
`"dashboard:page_parts"`. We keep the plan's names as the public words and run them on the core's
mechanism: `MishkaCommerce.Events.place/1` maps a name to a page key (`"commerce.order"`), a part
kind and an area, and a plugin registers with `use MishkaCommerce.Slot, place: "commerce:order:side"`,
which is the core's part plus the store's switch. A name that is not a place on a page but a list
(rates, carriers, product kinds, report kinds, import formats) is a plugin kind: a guarded_struct
contract module on an installer event of that same name, read through `MishkaCommerce.Plugins`.

This closes the `FRICTION.md` row of 2026-12-21.

## Considered options

- One installer event per place, each with our own payload and our own drawing code. Refused: it
  copies what the core has (permissions per part, counts, malformed parts dropped, a test case), and
  hard rule 3 says use the core first.
- Only `PageParts`, with no `commerce:*` names. Refused: the design, the issues and the Extend page
  speak in those names, and a list such as rates is not a part of a page.

## Consequences

A place has two spellings (the plan's name and the page key with a kind); only `Events.place/1` knows
both. The Extend page lists places from that one function.
