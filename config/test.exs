# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

import Config

# The extension owns its own database when it is tested on its own, so it can be developed and
# released from its own repository without the CMS around it. Nothing in here reaches a dev, prod or
# published build: `config/` is outside the hex `files:` list and this file only loads under :test.
config :mishka_commerce, MishkaCommerce.Repo,
  username: System.get_env("POSTGRES_USER", "postgres"),
  password: System.get_env("POSTGRES_PASSWORD", "postgres"),
  hostname: System.get_env("POSTGRES_HOST", "localhost"),
  port: "POSTGRES_PORT" |> System.get_env("5432") |> String.to_integer(),
  database: "mishka_commerce_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  # Twelve at least: eight people at once (`MishkaCommerce.Test.AtOnce`) and the test itself each hold one.
  pool_size: max(System.schedulers_online() * 2, 12),
  ownership_timeout: :infinity

# A store is a site of the CMS and its people are users, so the schema this extension tests against
# has to include those domains, not just its own. Listing them here is what makes `mix ash.codegen`
# emit their tables into this extension's migrations.
config :mishka_commerce,
  ash_domains: [
    MishkaCommerce,
    MishkaCmsCore.Runtime,
    MishkaCmsCore.Accounts,
    MishkaCmsCore.Notify,
    MishkaCmsCore.Mail
  ]

config :mishka_commerce, MishkaCommerce.TestEndpoint,
  http: [ip: {127, 0, 0, 1}, port: 4114],
  # A shop is on https, and a provider sends a buyer back to nothing else.
  url: [scheme: "https", host: "localhost", port: 443],
  secret_key_base: String.duplicate("mishka-commerce-standalone-test-secret", 2),
  pubsub_server: MishkaCmsCore.PubSub,
  server: false,
  # Without this Phoenix answers "no \"500\" html template defined" and hides the real exception.
  render_errors: [formats: [json: MishkaCommerce.TestErrorJSON], layout: false],
  live_view: [signing_salt: "mishka-commerce-test-salt"]

# A fixed JWT key is fine: it signs tokens that live and die inside one test run.
config :mishka_cms_core,
  token_signing_secret: String.duplicate("mishka-commerce-test-jwt-secret", 2)

# `ApiTenantLookupPlug` resolves the tenant from the Host header in a real request and from
# `conn.host` under this flag, because a test builds its conn rather than receiving one over a socket.
# Without it every request is answered 400 `missing_host`.
config :mishka_cms_core, env_test?: true

config :ash, policies: [show_policy_breakdowns?: true], disable_async?: true

# A message the locale has no translation for reads as its text behind a `"[<locale>] "` marker, so a
# test sees a word go through `MishkaCmsCore.Gettext` in the reader's locale without a `.po` for it.
config :mishka_cms_core, :gettext_marks_untranslated, true

# The languages an amount is read in by the suite, fetched once by `mix localize.download_locales ar de fa`. Any other
# reads as English, and nothing is fetched while a test runs, so a test reads the same digits on every machine.
config :localize,
  allow_runtime_locale_download: false,
  locale_cache_dir: Path.expand("../_build/test/localize_locales", __DIR__)

# Jobs are asserted on, not run, so nothing drains a queue behind a test's back.
config :mishka_commerce, Oban,
  repo: MishkaCommerce.Repo,
  testing: :manual,
  queues: false,
  plugins: false

# A payment provider is answered by the test (`MishkaCommerce.Test.stub_pay/4`), never called.
config :mishka_pay, req_options: [plug: {Req.Test, MishkaPay.Client}]

# Boot-time settings seeding announces itself over PubSub; tests neither need nor assert it.
config :mishka_cms_core, seed_announce: false

# EVERY TEST SIGNS IN FROM 127.0.0.1, so the limits the CMS ships with would throttle the suite long
# before they throttled anybody guessing a password.
config :mishka_cms_core, MishkaCmsCore.Accounts.AuthRateLimit, limit: 1_000_000

# Hashing is the single slowest thing in a suite that creates a user per test.
config :bcrypt_elixir, log_rounds: 1

config :logger, level: :warning
config :phoenix, :plug_init_mode, :runtime

# The core's runtime asset compilers read these even when a test never invokes the binaries; without
# them the suite logs "esbuild/tailwind version is not configured". The profile names follow
# `:"#{host_app}_js"` / `:"#{host_app}_css"`, as `mishka_blog` and `mishka_document` name theirs.
config :esbuild,
  version: "0.28.2",
  mishka_commerce_js: [
    args: [],
    env: %{
      "NODE_PATH" =>
        Path.join(Path.expand("..", __DIR__), "priv/static/temp/js_assets/node_modules")
    }
  ]

config :tailwind,
  version: "4.3.5",
  mishka_commerce_css: [
    args: ~w(),
    cd: Path.expand("..", __DIR__)
  ]

# Swoosh boots an HTTP client for real delivery and refuses to start without one. Tests neither send
# nor need it — the test adapter captures what would have been sent.
config :swoosh, api_client: false

config :mishka_cms_core, MishkaCmsCore.Mailer, adapter: Swoosh.Adapters.Test

# Email goes to the test adapter unless a test picks another provider — see `MishkaCmsCore.Mail`.
config :mishka_cms_core, mail_dev_mailbox: true, mail_default_provider: "dev_mailbox"

# mishka_installer decides whether to start its own supervision tree (Mnesia registry, event and
# compile handlers) from `MishkaInstaller.__information__().env`, so that ITS suite runs without
# them — but a dependency is built in the host's env, so a test run inherits that and every
# `Hook.call` returns its input untouched: no dashboard widgets, no settings:register, no filter
# seams. `:project_env` is the library's own override, and it is kept because it works whenever it
# is consulted.
#
# IT IS NOT ENOUGH ON ITS OWN. `__information__/0` reads `System.get_env("MIX_ENV")` BEFORE this
# key, and the choice is a compile-time branch in the dependency — so an exported `MIX_ENV` at the
# moment `deps/` was built silently wins, and a routine `mix deps.get` is all it takes.
# `MishkaCmsCore.Application` therefore supervises whatever the library left out, ahead of the first
# plugin and in every environment; see `MishkaCmsCore.Application.installer_children/0`.
config :mishka_installer, project_env: :dev

config :mishka_installer, MishkaInstaller.MnesiaRepo,
  mnesia_dir: Path.expand(".mnesia/test"),
  essential: [MishkaInstaller.Event.Event, MishkaInstaller.Installer.Installer]

# Who writes orders in the tests about money.
config :mishka_commerce, placing: [MishkaCommerce.Test.Orders]

# A page reads its numbers for every burst, with no wait between two reads (`MishkaCommerceWeb.Shared.LiveSwitch`).
config :mishka_commerce, live_every: 0

# The counts of the shop are written by each test that looks at them, in its own transaction.
config :mishka_commerce, MishkaCommerce.Storefront.Tally, every: to_timeout(day: 1)

# So are the runs of the plugins.
config :mishka_commerce, MishkaCommerce.Extend.Runs, every: to_timeout(day: 1)

# A site's new language is written by each test that looks at it, in its own transaction.
config :mishka_commerce, MishkaCommerce.Storefront.Kept, speak: false

# A webhook is answered by the test (`Req.Test`), never sent, and its host leads where the test says.
config :mishka_commerce, MishkaCommerce.Extend.Sending,
  req_options: [plug: {Req.Test, MishkaCommerce.Extend.Sending}],
  resolver: {MishkaCommerce.TestHosts, :resolve}
