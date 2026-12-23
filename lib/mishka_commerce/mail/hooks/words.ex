# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Words do
  @moduledoc """
  Names the words of the emails, those of the plugins of the site too, on `runtime:translations:used_keys`, so "Remove unused" of the page Translations keeps them:
  they stand in no template.
  """

  use MishkaInstaller.Event.Hook,
    event: "runtime:translations:used_keys",
    initial: %{priority: 61}

  alias MishkaCommerce.Mail.Words

  @impl true
  def call(%{keys: keys, site_id: site_id} = data) when is_list(keys) do
    brought = if site_id, do: Words.brought(site_id), else: []
    {:reply, %{data | keys: Enum.uniq(keys ++ Words.all() ++ brought)}}
  end

  def call(data), do: {:reply, data}
end
