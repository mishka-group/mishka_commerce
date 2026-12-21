# Mishka Automation is reached only from modules that exist when it is loaded

Automation is optional (#22): Commerce must compile and run without it. Everything that uses one of
its modules (step types, templates, AI jobs, the ask call, the signal) lives under
`lib/mishka_commerce/automation/` and is defined only when `Code.ensure_loaded?(MishkaAutomation)`
holds at compile time; what needs no module of it (trigger labels, hub tools, knowledge sources) is
plain maps on its events. Pages ask one function, `MishkaCommerce.Automation.usable?/1`. A draft is
not a table: `Ask.draft/3` returns it to the page, and accepting it runs the ordinary action as the
person.

## Considered options

- The draft API #22 asks Automation for. Not needed: Automation now has `AI.Call.object/2` with a job
  name, which returns a typed answer.
- A stored `Draft` resource. Refused: it would keep model output and buyer text with no one needing
  it after the drawer closes.

## Consequences

CI compiles Commerce twice, with and without the dependency.
