# The plan's open owner questions, decided by default

Status: decided by default, owner may change. Question 3 is ADR 0014.

1. **Plan values on Mishka Cloud.** The design's samples (Free at 0 with 10 products, Hosted store at
   79 a month, a 1% fee on payments Cloud moves, none on cash or bank transfer) are the defaults of
   the install's config, read only by `MishkaCommerce.Limits`. A self-hosted install has Cloud mode
   off and no limit. The owner changes the numbers in config, not in code.
2. **The Storefront page** stays one page as designed (blocks, search, feeds, policies, links to the
   page builder). It does not shrink to a list of links.
4. **The phone** is the same admin on a narrow screen, not a native app.
5. **Labels and milestones** stay: `plan`, `stage`, `page`, `design`, `research`, `needs`; everything
   in milestone 0.0.1.
6. **The first release.** All stages C0 to C14 are built before 0.0.1 is released, in the waves of
   `docs/plan/build-order.md`, because the owner asked for the whole shop. If a cut is ever needed,
   it falls after wave 6 (C0 to C8).
