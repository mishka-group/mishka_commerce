# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Hooks.Words do
  @moduledoc """
  Names the words of the shop on `runtime:translations:used_keys`, so "Remove unused" of the page Translations keeps them:
  no template holds those `MishkaCommerce.Storefront.Words` says.
  """

  use MishkaInstaller.Event.Hook,
    event: "runtime:translations:used_keys",
    initial: %{priority: 60}

  alias MishkaCommerce.Storefront.Words

  @impl true
  def call(%{keys: keys} = data) when is_list(keys),
    do: {:reply, %{data | keys: keys ++ Words.all()}}

  def call(data), do: {:reply, data}
end
