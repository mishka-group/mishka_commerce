# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# Used by "mix format". `migrate` rewrites deprecated syntax (`unless`, charlists, bitstring
# modifiers, pipe call parens), so `mix format --check-formatted` fails on it.
[
  import_deps: [
    :ash_oban,
    :ash_postgres,
    :ash_phoenix,
    :ash_state_machine,
    :ash_events,
    :ash_json_api,
    :ash,
    :mishka_gervaz,
    :guarded_struct,
    :stream_data
  ],
  subdirectories: ["priv/*/migrations"],
  plugins: [Spark.Formatter, Phoenix.LiveView.HTMLFormatter],
  migrate: true,
  inputs: ["{mix,.formatter}.exs", "{config,dev,lib,test}/**/*.{heex,ex,exs}"]
]
