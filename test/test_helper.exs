# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# The CMS's test boot, as every extension's suite runs it: the repo and its sandbox, the endpoint,
# the core's plugins and this extension's, awaited by message, and the test plugins a killed run
# left behind swept first.
:ok =
  MishkaCmsCore.Test.Boot.start!(
    otp_app: :mishka_commerce,
    repo: MishkaCommerce.Repo,
    endpoint: MishkaCommerce.TestEndpoint,
    plugins: MishkaCmsCore.Application.plugins() ++ MishkaCommerce.Application.plugins(),
    sweep: ["Elixir.MishkaCommerce.Test.Hooks."]
  )

ExUnit.start(assert_receive_timeout: 2_000)
Ecto.Adapters.SQL.Sandbox.mode(MishkaCommerce.Repo, :manual)
