# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TenantTest do
  use MishkaCommerce.Test.TenantCase,
    domain: MishkaCommerce,
    except: [MishkaCommerce.EventLog],
    async: true

  alias MishkaCommerce.Store.StoreProfile

  @impl true
  def row(StoreProfile, %{profile: profile}), do: profile
end
