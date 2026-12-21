# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# The CMS's test boot with Commerce's plugins and permission names, awaited by message, and the test
# plugins a killed run left behind swept first.
:ok =
  MishkaCommerce.Test.setup!(
    otp_app: :mishka_commerce,
    repo: MishkaCommerce.Repo,
    endpoint: MishkaCommerce.TestEndpoint,
    sweep: ["Elixir.MishkaCommerce.Test.Hooks."]
  )

ExUnit.start(assert_receive_timeout: 2_000)
Ecto.Adapters.SQL.Sandbox.mode(MishkaCommerce.Repo, :manual)
