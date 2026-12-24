# A rule is parts by name, and a run of it is a row

A rule of a store (#57) is data: an event, up to three conditions and up to three steps, each the key of something Commerce or a plugin knows,
with a value. Nothing a seller writes is run as code or drawn as a template.

A notice of Commerce comes after its transaction. For each rule that waits for it one row is written (`RuleRun`), and a job (AshOban) does it: it
asks the database whether the conditions hold for that record, then does the steps one after the other and notes each.

The design runs a rule as a workflow of Mishka Automation. It was not built so: a store without that extension could have no rule at all, and the
issue asks for the small kind that is built in. A store that has it is led there for a wait, a branch or another system.

What follows from the row:

- **Once an event.** The key of what happened is unique for a rule. An event that comes once in the life of an order, such as "paid", is once for
  the order, though a step is taken back and done again.
- **No circle.** What a step changes carries the run (`by_rule` in the payload of its notices), and no rule hears such a notice. If another
  system answers it back and forth, the run after the tenth in an hour for one record is stopped.
- **A second try goes on** from the step that failed. It does not ask the conditions again: a step that is done may have changed them.
- **A change of the rule counts from the next run.** The row has the parts as they were when it heard.

A rule works as the system, so it could do what its maker may not. Who makes, changes or tries out a rule must hold the permission of all it
looks at and does; to switch one off the settings are enough. The log of runs tells who keeps the settings that it ran and how it went. Which
order it was, and the sentence of a failure, are for who may read orders.

A notice that is lost, because the server stops between the transaction and the notice, is not heard later. A shop that needs the certainty reads
the order itself.
