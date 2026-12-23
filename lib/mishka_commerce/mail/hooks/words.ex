# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Words do
  @moduledoc """
  Names the small words of the emails on `runtime:translations:used_keys`, so "Remove unused" of the page Translations keeps them:
  they stand in no template.
  """

  use MishkaInstaller.Event.Hook,
    event: "runtime:translations:used_keys",
    initial: %{priority: 61}

  alias MishkaCommerce.Mail.Kind
  alias MishkaCommerce.Storefront.Kit

  @impl true
  def call(%{keys: keys} = data) when is_list(keys) do
    buttons = for %{button: button} <- Kind.own(), do: button
    {:reply, %{data | keys: Enum.uniq(keys ++ Map.keys(Kit.mail_words()) ++ buttons)}}
  end

  def call(data), do: {:reply, data}
end
