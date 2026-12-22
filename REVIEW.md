# Reviewing a change to Mishka Commerce

For a person or an agent who reviews. The rules a change follows are in [AGENTS.md](AGENTS.md).

## Important

Report these first, and hold the change for them:

- **One store sees or changes another's**: a read, a write, a count, a job or a plugin call without the store's `site_id`, or one
  that takes it from what a browser sent.
- **A buyer or a visitor learns what is not theirs**: a hidden field that can be filtered, sorted or counted by; a different
  answer for an address the store knows.
- **Money or stock is wrong**: a float, an amount without its currency, a check and a write in two steps, a job that does its
  work twice when it runs twice, a refund or a hold that can end twice.
- **A secret or a buyer's data is written down**: in a log, an error, telemetry, a job's arguments or a page.
- **An action nobody guards**: no policy, or `authorize?: false` outside what `docs/agents/ash.md` allows.
- **A plugin that fails and is taken for a yes**, or a final action that can happen without its confirm.

## How

- A claim names its file and line, and says what goes wrong for whom. One you could not confirm in the code is a question.
- Leave out what `mix ci` checks (format, warnings, copies, types), `mix.lock`, and what a tool wrote: `dependency-rules.md`,
  the design's `site/`, the sample data in `lib/mishka_commerce/dev/data/`.
- At most five remarks on style, the most useful ones, after everything else.
- Nothing important found is a good review: say what you checked.
