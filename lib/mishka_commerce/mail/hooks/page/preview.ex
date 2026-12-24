# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Hooks.Page.Preview do
  @moduledoc """
  The states the pages behind the links of an email are previewed in, on `runtime:page:preview_states`
  (`MishkaCommerce.Mail.LinkSource.sample/3`): a preview has no key, and must show nobody's order.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "runtime:page:preview_states", initial: %{priority: 61}

  alias MishkaCommerce.Mail.LinkPages

  @impl true
  def call(%{page: %{record: record}, states: states} = given) do
    more =
      for {id, label} <- record |> LinkPages.kind() |> states(),
          do: %{id: id, label: label, params: %{}}

    {:reply, %{given | states: states ++ more}}
  end

  def call(given), do: {:reply, given}

  defp states(:order),
    do: [{"order", gettext("An order")}, {"back", gettext("Something to send back")}]

  defp states(:pay), do: [{"pay", gettext("To be paid")}]

  defp states(:stop),
    do: [{"stop", gettext("The question")}, {"stopped", gettext("After the press")}]

  defp states(:confirm),
    do: [{"confirm", gettext("The question")}, {"yes", gettext("After the press")}]

  defp states(_another_page), do: []
end
