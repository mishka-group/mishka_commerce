# Plugins, keys and webhooks: a guide of the area

Read this before you change `lib/mishka_commerce/extend/`, the pages Extend, One plugin and Developers, or anything that tells the outside.
Why it is so is in ADR 0055 to 0059 and 0080 to 0083. How to write a plugin is in [the usage rules](../../usage-rules.md) and
[docs/plugins](../plugins/README.md).

## Where things are

| What | Where |
|---|---|
| the plugins of the install, from the registry of mishka_installer | `extend/installed.ex`; one row of the page with its switch and health: `extend/plugin_row.ex`, which has no table |
| a store's switch, and a plugin's settings opened | `plugins.ex`: `switch/4`, `on?/2`, `settings/2` |
| the runs, counted and written once a minute | `extend/runs.ex` into `extend/plugin_day.ex`; what they say: `extend/health.ex` |
| what a store filled in for a plugin | `extend/plugin_settings.ex`, its form in `__fragments/settings_form.ex`, checked in `__validations/fitting_settings.ex` |
| each name of `MishkaCommerce.Events` in plain words, and whether it runs yet | `extend/points.ex` |
| API keys | `extend/api_key.ex`; the rights `extend/rights.ex`; the one door for who shows a key: `extend/keys.ex` |
| webhooks | `extend/webhook.ex`, `extend/webhook_delivery.ex` with the job `:deliver` |
| what the outside is told, and with which body | `extend/outward.ex`, `extend/body.ex`; from what happened to the call: `extend/telling.ex` |
| what happened and is still to be told, the one door for who must hear it for sure | `extend/happening.ex` with the job `:hand` (`__changes/hand.ex`); written by `resources/__changes/tell.ex` |
| how many webhooks, how often a test, and when one is turned off by itself | `__validations/room.ex`, `__changes/pace.ex`, `__changes/reckon.ex` |
| a call: signed, judged, sent | `extend/sending.ex`; the tries: `extend/__changes/send.ex` |
| the pages | `live/admin/dashboard/extend/`, `module/`, `developers/`; their words and cards in `parts/extend/` |
| for tests | `MishkaCommerce.TestHosts` (`test/support/hosts.ex`): a name that leads where the test says; `MishkaCommerce.TestLoyalty`: a plugin of five modules |

## What must stay true

1. There is one list of plugins, the installer's. No table of ours says which plugin is there.
2. One switch turns every module of a plugin, in one store alone. `Plugins.switch/4` asks who may first, and other plugins after.
3. What a plugin raises is caught where it is asked (`Failure.guarded/3`, `PluginRun`), counted, and shown by the name of the error. Its
   message is never kept, sent or shown.
4. A secret goes one way: into the form and into the row, sealed. No page, log, event, history or JSON has it. The plaintext of a new key and
   of a signing secret is in the metadata of the answer once, and in the page until its window closes.
5. A key is known by its SHA-256. `Keys.open/1` gives one answer for a wrong, revoked and ended key, and the rights the key has now: never more
   than its maker holds at that moment.
6. A webhook's address is judged as it is saved and again before each call, and the call goes to the address that was judged. No redirect is
   followed. What was answered is kept as a number, never as a text.
7. A body has no email, name or address of a buyer. A new field of `Extend.Body` is named there by hand.
8. Off means nothing is sent, and nothing of meanwhile later.
9. What the outside, a rule or Automation must hear is a `Happening`, written in the transaction of what it tells. `PluginRun.tell/4` is for
   the plugins of this server, and may lose one.
10. PubSub carries an id and a store and nothing else of a row (`Topics.broadcast/3`), since each subscriber would read a secret in it.
11. A secret is sealed and opened with its place (`Secret.place/3`). A sealed text from anywhere else is a text somebody typed.
12. Keys, webhooks, deliveries, runs and settings are the store's: another store's cannot be read, pressed or guessed.

## To add

- **An event for the outside**: a line in `Extend.Outward` (its name, its notice, its words) and what it carries in `Extend.Body`. A name that
  went out is never changed.
- **Somebody who must hear for sure**: a module with the behaviour `Extend.Happening`, named in `listeners/0` of its area. It may be handed the
  same one twice, so it keeps the happening's id in a unique row, and does the slow work in a job of that row.
- **A right of a key**: a line in `Extend.Rights` with the permissions it stands for. The API (lane 8.4) asks `Keys.may?/2`.
- **A name in `Events`**: its words in `Extend.Points`, and out of its list of what is not there yet once it runs. Then
  [docs/plugins/events.md](../plugins/events.md), which a test compares.

## Traps

- The list is read again for each reader: it asks the registry and one query, never each plugin.
- `Webhook` has a read without the removed ones and one with (`:every`). A delivery names a removed webhook, so it takes the second.
- A resource with a `before_transaction` and a policy that is a filter is refused by Ash on create, unless the action says
  `allow_post_action_authorization? true`.
- `news:` of the change `Tell` is asked twice, in the transaction and after it: it reads and never writes.
- A test that wants the calls of a webhook runs the queue `:commerce_told` first (`World.listen/1`).
- `Runs.flush/1` writes at once, for a test. A page shows what was written, so up to a minute late.
