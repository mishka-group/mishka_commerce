# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Checks.AdminAction do
  @moduledoc """
  Whether an action is the admin's, and so asks for the area's permission. It is, unless its name says
  who else it is for:

    * `public_...`: a visitor's (`:public_get`);
    * `my_...`: a signed-in buyer's own (`:my_orders`, `:my_ask_return`);
    * `system_...`: a job's, a webhook's or a signal's (`:system_sync`).

  The resource writes a policy for each of those itself. One without a policy is refused to
  everybody, as Ash refuses an action no policy is about, so a forgotten one fails closed.
  """

  use Ash.Policy.SimpleCheck

  @others ["public_", "my_", "system_"]

  @impl true
  def describe(_opts), do: "action is the admin's"

  @impl true
  def match?(_actor, %{subject: %{action: %{name: name}}}, _opts),
    do: not String.starts_with?(Atom.to_string(name), @others)
end
