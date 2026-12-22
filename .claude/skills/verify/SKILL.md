---
name: verify
description: See a change to Mishka Commerce working as a seller, a buyer or a master would, in a running CMS with the sample stores. Use it after a change to a page, an action, a permission or a plugin and before saying it works, or when someone asks to run, try, check or show it.
---

# See it work

A green suite says the code does what its tests ask. This says a person can use it. Test data only.

## 1. A CMS with Commerce in it

Commerce has no app of its own: it runs inside [Mishka CMS](https://github.com/mishka-group/mishka_cms). When a CMS that
loads this checkout is running already, and is yours to use, go to step 2. Otherwise, with `mishka_cms`, this repo and the Mishka
repos you change cloned side by side:

1. Link this repo, and each Mishka repo you change, into `mishka_cms/__extensions/`.
2. Turn Commerce on in the host: `docs/agents/extension-wiring.md`, "Turning it on in the host". Those lines are never
   committed.
3. In `mishka_cms`, with PostgreSQL 18 on `localhost`, a database name and a port nobody else uses:

```bash
export DB_NAME=<a name of your own> PORT=<a free port>
mix deps.get && mix assets.setup
mix dev_reset                        # drops and remakes $DB_NAME, never run it on a database somebody uses
mix copy_js_assets
mix run priv/repo/dev_seeds.exs      # three sites, their people, and the sample store of each
mix phx.server
```

## 2. Sign in

| Who | Where | Account |
|---|---|---|
| owner of a store | `http://localhost:<port>/auth` | `admin@localhost.test` |
| owner of another store | `http://site-a.localhost:<port>/auth` | `admin@site-a.test` |
| somebody with no permission | the store's `/auth` | `viewer@localhost.test` |
| a master | `http://localhost:<port>/auth?master_user=true` | `master@example.com` |

Their password is the default of `user/2` in `mishka_cms_core/lib/mishka_cms_core/dev/generator.ex`. Write it nowhere. Use a
browser profile for each person.

The pages are `/admin/dashboard/commerce`, and under it `products`, `customers`, `stock`, `settings` and `languages`.

## 3. Use what you changed

- **Do the job from start to end**, by the controls of the page: change it, save, reload, and read it again.
- **Do it wrong**: an empty form, a letter in a price, the same press twice.
- **Do it as a master**, on All stores and on one store.
- **Look at it** on a phone's width, in a store that has nothing yet, and on `site-b`, whose language is written from the
  right.
- A change to a plugin point: switch the plugin off for one store and see the other keep it.

## 4. One thing that must be refused

Pick the one your change could have broken, and see it refused with a sentence, with nothing written:

| Try | The answer |
|---|---|
| publish a product that has no price | the save is refused and says what is missing; it stays a draft |
| open a product of `localhost` by its address while signed in on `site-a` | it is not found |
| open `/admin/dashboard/commerce/products` as `viewer@localhost.test` | no page of Commerce opens |

## 5. Show it

- What you did, step by step, and what you saw: a picture of the page before and after, with its address.
- What was refused, with its sentence.
- The errors of the browser's console and of the server's log during it, or that there were none.
- What you did not try.

A page that is wrong is a finding, also when your change did not cause it: name it, and fix it only when it is part of the
task.
