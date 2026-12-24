# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Hooks.TopbarNeeds do
  @moduledoc """
  What waits in the shop, in the bell of the top bar (`MishkaCmsCore.Layouts.TopbarNeeds`): the lines of "Needs you" on the
  Overview, the very same ones (`MishkaCommerce.Numbers.Needs`), on every page of the admin.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "topbar:needs", initial: %{priority: 60}

  alias MishkaCommerce.Numbers.Needs

  @tones %{bad: :error, warn: :warn, info: :info}

  @impl true
  def call(%{needs: needs, current_user: %{} = user} = data) do
    ours =
      for need <- Needs.of(user) do
        need
        |> Map.take([:title, :count, :detail, :link, :priority])
        |> Map.merge(%{
          id: "commerce-" <> need.id,
          tone: @tones[need.tone],
          group: gettext("Commerce"),
          group_id: "mishka_commerce"
        })
      end

    {:reply, %{data | needs: needs ++ ours}}
  end

  def call(data), do: {:reply, data}
end
