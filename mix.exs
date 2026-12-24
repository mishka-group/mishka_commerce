# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.MixProject do
  use Mix.Project

  @version "0.0.1"
  @source_url "https://github.com/mishka-group/mishka_commerce"

  def project do
    [
      app: :mishka_commerce,
      name: "Mishka Commerce",
      version: @version,
      elixir: "~> 1.20",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      compilers: compilers(Mix.env()),
      consolidate_protocols: Mix.env() != :dev,
      aliases: aliases(),
      elixirc_paths: elixirc_paths(Mix.env()),
      test_ignore_filters: [&String.starts_with?(&1, ["test/support/", "test/credo/"])],
      description: description(),
      usage_rules: usage_rules(),
      package: package(),
      homepage_url: "https://mishka.tools/cms/extensions/commerce",
      source_url: @source_url,
      docs: [
        main: "readme",
        source_ref: "v#{@version}",
        extras: ["README.md", "CHANGELOG.md", LICENSE: [title: "License"]],
        source_url: @source_url
      ],
      dialyzer: dialyzer()
    ]
  end

  # `:ash_signals` finds every listener of each Ash signal once per build and writes its dispatch
  # modules into the project that compiles it, so only the top project may run it: the CMS does,
  # for every extension. This suite, run on its own, is the top project.
  defp compilers(:test), do: [:ash_signals] ++ Mix.compilers()
  defp compilers(_env), do: Mix.compilers()

  defp description do
    "A shop inside Mishka CMS: one install, many stores, each with its own payments, as an extension."
  end

  # `lib` and nothing generated: `priv/repo` and `priv/resource_snapshots` are made by
  # `mix ash.codegen` for the standalone test database, with tables this extension does not own, and
  # `config` and `test` exist only to run the suite on its own.
  defp package do
    [
      licenses: ["Apache-2.0"],
      maintainers: ["Shahryar Tavakkoli"],
      files:
        ~w(lib priv/cms_ui_kits .formatter.exs mix.exs LICENSE README* CHANGELOG.md usage-rules.md usage-rules),
      links: %{
        "Mishka Commerce" => "https://mishka.tools/cms/extensions/commerce",
        "GitHub" => @source_url,
        "Sponsor" => "https://github.com/sponsors/mishka-group",
        "Contributors" => "#{@source_url}/graphs/contributors"
      }
    ]
  end

  def cli do
    [
      preferred_envs: [
        ci: :test,
        "mishka_commerce.credence": :test,
        "mishka_commerce.authorizers": :test
      ]
    ]
  end

  # The CMS adds both to its own: the queues below, and the Postgres type an amount is stored in
  # (`MishkaCmsCore.Runtime.Handlers.BootHandler.postgres_extensions/2`).
  def application do
    [
      extra_applications: [:logger],
      mod: {MishkaCommerce.Application, []},
      env: [
        oban_queues: oban_queues(),
        postgres_extensions: [
          AshMoney.AshPostgresExtension,
          MishkaCommerce.Storefront.SearchFunctions
        ]
      ]
    ]
  end

  # The queues Commerce's jobs run in, which the CMS adds to its own Oban
  # (`MishkaCmsCore.Runtime.Handlers.BootHandler.extension_queues/2`).
  defp oban_queues do
    [
      commerce: 10,
      commerce_mail: 5,
      commerce_numbers: 2,
      commerce_io: 2,
      commerce_hooks: 5,
      commerce_told: 5,
      commerce_pay: 5
    ]
  end

  # `mix usage_rules.sync` writes the dependencies' rules between its own markers at the end of
  # dependency-rules.md, as links that start at the root, and leaves what is written by hand above them.
  # The pattern takes the rules for Elixir and OTP too, which are usage_rules' own.
  defp usage_rules do
    [
      file: "dependency-rules.md",
      usage_rules: [{~r/.*/, link: :markdown}]
    ]
  end

  defp deps do
    [
      {:ash, "~> 3.42"},
      {:ash_postgres, "~> 2.16"},
      {:ash_phoenix, "~> 2.3"},
      {:ash_oban, "~> 0.10.3"},
      {:ash_state_machine, "~> 0.3.1"},
      {:ash_events, "~> 0.8.2"},
      {:ash_json_api, "~> 1.8"},
      {:ash_money, "~> 0.2.8"},
      {:ex_money, "~> 6.6"},
      {:ex_money_sql, "~> 2.4"},
      {:oban, "~> 2.24"},
      {:telemetry, "~> 1.4"},
      mishka_dep(:guarded_struct, "~> 0.1.12"),
      mishka_dep(:mishka_cms_core, "~> 0.0.10"),
      mishka_dep(:mishka_installer, "~> 0.1.19"),
      mishka_dep(:mishka_gervaz, "~> 0.0.16"),
      mishka_dep(:mishka_pay, "~> 0.0.4"),
      {:igniter, "~> 0.9", only: [:dev, :test]},
      {:usage_rules, "~> 1.3", only: [:dev]},
      {:lazy_html, "~> 0.1", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.20.0", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:jump_credo_checks, "~> 0.7.1", only: [:dev, :test], runtime: false},
      {:ex_slop, "~> 0.4.5", only: [:dev, :test], runtime: false},
      {:ex_dna, "~> 1.6", only: [:dev, :test], runtime: false},
      {:credence, "~> 0.8.1", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  # A Mishka package is its sibling checkout `../<name>` when this repo sits in the folder that holds
  # the family (`../mishka_cms_core` is there too), and its Hex release otherwise, so a lone old
  # checkout beside this one is never taken. Only a git checkout counts, so the copy Mix fetched into
  # a host's `deps/` never does, and a `hex.*` task always takes Hex, as a package must. A sibling
  # overrides the one another sibling asks for: in a worktree, whose siblings are links, the same
  # checkout has two paths.
  defp mishka_dep(name, requirement) do
    sibling? =
      Enum.all?([:mishka_cms_core, name], &File.dir?(Path.expand("../#{&1}/.git", __DIR__))) and
        not Enum.any?(System.argv(), &String.starts_with?(&1, "hex."))

    if sibling?, do: {name, path: "../#{name}", override: true}, else: {name, requirement}
  end

  # `test/support` is compiled in the test env, where `mix ci` runs dialyzer. It calls `Mix` and, from
  # `mix mishka_commerce.credence`, Credence; neither is in the default PLT.
  defp dialyzer do
    [
      plt_add_apps: [:mix, :ex_unit, :credence],
      ignore_warnings: ".dialyzer_ignore.exs"
    ]
  end

  # `test`: the suite's database is made from the resources it reaches, the core's included (`mix ash.codegen`
  # writes the gitignored migrations; `ash.setup` runs them). `ci`: the audit comes first, since after `compile`
  # Mix has pruned the code path and the Hex archive's task is gone.
  defp aliases do
    [
      test: ["ash.setup --quiet", "test"],
      ci: [
        "hex.audit",
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "mishka_commerce.credence",
        "mishka_commerce.authorizers",
        "sobelow --config",
        "deps.audit",
        "deps.unlock --check-unused",
        "dialyzer",
        "ex_dna --max-clones 0",
        "test --warnings-as-errors"
      ]
    ]
  end

  defp elixirc_paths(:test), do: elixirc_paths(:dev) ++ ["test/support"]
  defp elixirc_paths(:dev), do: ["lib", "dev"]
  defp elixirc_paths(_), do: ["lib"]
end
