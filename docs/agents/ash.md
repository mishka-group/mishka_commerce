# The Ash ecosystem: what Mishka Commerce uses, and why not yet

Hard rules 21 and 22. Read the newest docs before designing: hexdocs for each package at the
version in `mix.lock` (and the newest one), its CHANGELOG, and the Ash blog
(<https://ash-hq.org/blog>). The local copies are in `deps/<pkg>/documentation`.

These facts were read in the docs or found in sibling extensions (Ash 3.38.1 to 3.42.0, AshPostgres
2.16.0, AshOban 0.10.3; last read 2026-12-20). Check a fact again when you first rely on it.

## Always

- **Multi-tenant:** every resource is a site row, `multitenancy do strategy :attribute; attribute
  :site_id; global? false end`, read and written only through Ash with the tenant.
- **Event-based:** every change is broadcast (`Ash.Notifier.PubSub`, the topics of #3) and fires a
  mishka_installer event; a resource reacting to another's action is a signal (below).
- **Logged:** the extension has its own event log (AshEvents), so every tracked resource shows in
  Activity with no wiring in the core (#4). `mishka_document` has one to read.

## Signals (Ash 3.36+)

A resource that reacts to another resource's action listens to a signal: not an `after_action` that calls the other domain.
A notifier is only for at-most-once effects after commit (PubSub). Another extension extends us through mishka_installer
events, never our signals.

`deps/ash/documentation/topics/resources/signals.md`, `dsls/DSL-Ash.Signals.md`, and the blog
post <https://ash-hq.org/blog/introducing-signals/>.

- A signal module (`use Ash.Signals`, `signals do signal :name do argument … end end`) is the
  contract. The emitting action declares `emit Module, :name, fields: [...]`; the listening
  resource declares `signals_in do from Module do on :name, :action, opts end end`.
- Inline delivery (the default) runs the listener as a nested action in the emitter's
  transaction: a failing listener rolls the emitter back. `delivery: {AshOban.Signals, queue: …}`
  inserts a job in the same transaction that runs after commit and retries.
- Listeners run as the emitter's actor and tenant, so policies apply. Compile-time checks catch an
  unknown signal or field. `Ash.Signals.Test.assert_emits_signal/4` in tests.
- Fire and forget: when the caller needs a result back, call the other resource directly.
- An inline listener that refuses rolls the emitter back. A slow listener, or one that should hear
  later, uses the `AshOban.Signals` delivery; the emitter does not change.
- A listener's policy lets only the signal in, so no person runs it by hand.
- **The lock of the event log comes first:** an action AshEvents logs takes one lock for its whole store before it writes its row, and
  keeps it to the end. An action that locks other rows in a `before_action` calls `EventLock.wait/2` before them.
- **What such an action decides, it decides about the row it locked:** put that row in as `data` of the changeset. A value equal to the
  one in `data` is dropped as no change, so with the row of an old page the write is lost and the answer is still yes.
- **Lock order:** when an inline listener locks rows of its own, write down one order for the whole
  chain. A listener that would lock the other way is delivered after commit.
- The `:ash_signals` compiler runs only in the top project: the CMS runs it for every extension, and
  this repo's `mix.exs` adds it only in the test env, where the suite is the top project.

Commerce emits one: `:customer_merged` of `MishkaCommerce.Buyers.Signals`, inline, heard by each resource whose rows a
merge moves (ADR 0022).

## A `system_` action: who may run it, and how

An action whose name starts with `system_` is for a job, a webhook, a signal, or our own code acting for the store. Its
policy is `forbid_if always()`, so no person ever passes it; `authorizers_test.exs` fails on one without a policy.

- **A job or a signal** is let in by its own check, a `bypass` on `AshObanInteraction` or the signal's.
- **Code that is no job** (what `MishkaCommerce.Stock` does with a hold) runs it with `tenant:` and `authorize?: false`,
  and with no actor. That is allowed under all of these, and nowhere else:
  1. the call stands in a module of the area that owns the resource, never in a page, a controller, a plugin or another
     area;
  2. others reach it through a public function of that module whose `@doc` says who may call it and when
     (`Stock.take/3`);
  3. who asked was checked before, by the action or the door that led here;
  4. the `tenant:` is the store the caller names, or the `site_id` of a record Commerce read itself, never a value
     a browser or a plugin sent.
- **A read with `authorize?: false`** follows the same four, and gives a page only what its reader may see.

## What a visitor is not shown

Hard rule 25: no answer tells it.

A filter or a sort on a hidden field gives its
value away, and Ash does not hold one that goes through a relationship to the field policies at
its end. So on a resource with a `public_` or `my_` read, or reached from one: a field that is not
for everybody has a field policy, `filterable? false` and `sortable? false` (leaving it out of a
`select` hides nothing); a relationship to a resource with such fields is private, or has the same
two; a public aggregate counts only rows that person may read. A page of the admin's that filters
on such a field uses a private calculation with an argument, as `Product.found_by` does.
`test/mishka_commerce/visitor_leaks_test.exs` walks every resource; an exception is named there
with its reason.

## AshOban triggers on site rows

A trigger's scheduler runs with no tenant (`list_tenants` defaults to `[nil]`), so on a
`global? false` resource it fails with "require a tenant". The way that works: the
trigger reads through a system-only read action (`multitenancy :allow_global`, keyset pagination) with `use_tenant_from_record? true`. It is one query over every
site per tick, and each job carries its row's site, so the worker's read and action run in that site.
The policy of that read lets only AshOban's private context pass. Not `list_tenants`: a function that
returns every site id is a query per site per tick, most of them empty.

## Temporal resources (Ash, experimental)

The first choice for "the state at a past time" and "a change that takes effect later", before AshPaperTrail, AshEvents or
event sourcing.

`deps/ash/documentation/topics/advanced/temporal-resources.md`, the AshPostgres guide
`temporal-resources`, and <https://ash-hq.org/blog/introducing-temporal-resources/>.

- `temporal do strategy :context; attribute :valid_at end` on a resource whose period attribute
  is an `Ash.Type.Range` over `:utc_datetime_usec`. `as_of:` on reads, writes, loads, aggregates
  and calculations, passed like `tenant`; `now()` is anchored to it. A write `as_of` a future
  time schedules a change with no job.
- AshPaperTrail `mode :temporal_inline` keeps who changed what on the temporal rows.
- The blog's comparison: of paper trail, event-driven, event sourcing, AshEvents and temporal
  resources, only temporal resources answer "the state at a past time" in ordinary queries and
  take changes dated in the future, with the current state still in tables and ordinary app code.

**Requirements and limits:** AshPostgres on **PostgreSQL 18+** (`PRIMARY KEY (id, valid_at
WITHOUT OVERLAPS)`, `PERIOD` foreign keys with no `ON DELETE` / `ON UPDATE`), concurrent writes
retried up to 25 times then `AshPostgres.Temporal.WriteConflict`, one point in time per read,
custom changes and validations marked temporal-safe, manual actions not handled.

**PostgreSQL 18+ is required here** (`MishkaCommerce.Repo.min_pg_version/0`), as in the CMS and the
shared CI, so temporal resources may be used. Commerce uses none yet.

- A temporal read is one instant, never "all of history" (the guide's limits). A history a person pages
  through keeps its own rows.
- Every change, validation and preparation on a temporal resource declares `temporal_safe?/1`;
  `PERIOD` foreign keys take no `on_delete`, so cascades are written as Ash changes.

## Ash 3.42 (read 2026-12-15)

- **Keysets only on keyset pages** (`show_keysets_for_all_actions?` is false): a read page carries
  `__metadata__.keyset` on its rows only when the page was asked by keyset (`after`, `before`), or when
  the action is keyset-only. A page that needs "load older" asks by keyset from its first read.

## Learned while building the stock

- A read over every store that loads aggregates or calculations needs `multitenancy :bypass_all`; plain `:bypass`
  leaves the nested ones without a tenant.
- A nullable reference with `match_with: [site_id: :site_id]` takes `match_type: :simple`; `:full` refuses the null.
- The other side of such a reference needs `identity :one_per_store, [:id]`, for the key `(site_id, id)`.
- Two resources over one table: the second has `migrate? false`, and its relationships `reference ..., ignore?: true`.
- An atomic update whose filter says "there is enough" is the check and the write in one. Read `records: []` as "no".
- A race is tested on connections of its own (`race_test.exs`), and an answer that is neither yes nor the expected no
  fails the test: a deadlock looks like a refusal otherwise.

## Rate limits at the door

A counter that runs before any Ash action (an address, a key, a webhook) is
`MishkaCmsCore.Runtime.States.RateLimitState`. `ash_rate_limiter` limits one action per actor, and it
counts every run, not only the failures.

## Still to check before we write our own

- **AshStateMachine** (0.3.1) for a record that moves between states: a return, a shipment, a cart. Its
  refusal (`AshStateMachine.Errors.NoMatchingTransition`) is worded for a developer, so a page says it
  in its own translated sentence. The order flow is different: its steps are data a store and a
  plugin add to (#28), so a fixed table of states does not fit it.
- **AshArchival** (2.0.5): it turns every destroy into an archive and filters archived rows out of
  reads. The core uses it for its runtime resources. Decide per resource whether "archived" is a state
  the lists show, or a deleted row that is kept.
- **AshPaperTrail**: `mishka_blog` uses it for versions. The log of Commerce is AshEvents (#1), so say
  why before adding both to one resource.
