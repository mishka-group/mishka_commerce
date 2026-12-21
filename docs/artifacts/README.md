# Artifacts

Illustrated guides that people and agents may read. Reading them is optional: no task depends on one.
There is none yet.

Each artifact is a folder named by its slug:

```
docs/artifacts/<slug>/index.html   one self-contained page, with inline CSS and no outside scripts or fonts
docs/artifacts/<slug>/images/      the screenshots it shows, as .webp
```

Every artifact is listed here and in [../INDEX.md](../INDEX.md) with its slug and one line on what it
holds. Every label and behaviour in a guide comes from the running app or from `lib/`; what does not
match is listed in the guide's "Known gaps".

A "Gap." callout in a guide links its GitHub issue and has a line in [../../TODO.md](../../TODO.md); the
PR that fixes the gap removes both (see AGENTS.md, "Known gaps").
