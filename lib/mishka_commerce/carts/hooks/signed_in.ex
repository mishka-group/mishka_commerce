# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Hooks.SignedIn do
  @moduledoc """
  Gives a guest's cart to the account they signed in to, on `web:request:visitor_signed_in`, before their next page is drawn
  (`MishkaCommerce.Carts.Claim`). When it raises, the CMS asks again on the next request.
  """

  use MishkaInstaller.Event.Hook, event: "web:request:visitor_signed_in", initial: %{priority: 60}

  alias MishkaCmsCore.Install.Extensions
  alias MishkaCmsCore.Runtime.VisitorKey
  alias MishkaCommerce.Carts.Claim

  @impl true
  def call(%{site_id: site_id, user_id: user_id, visitor_key: key} = given) do
    if Extensions.active?(site_id, :mishka_commerce),
      do: :ok = Claim.run(site_id, VisitorKey.hash(key), user_id)

    {:reply, given}
  end
end
