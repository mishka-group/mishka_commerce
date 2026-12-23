# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Changes.InTime do
  @moduledoc """
  Writes the job that sends a letter, in the transaction of the letter and for the time its email goes
  (`MishkaCommerce.Mail.Moments.wait/1`).
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Mail.Moments

  @impl true
  def change(changeset, _opts, _context) do
    Changeset.after_action(changeset, fn %{resource: resource, tenant: site_id}, letter ->
      trigger = AshOban.Info.oban_trigger(resource, :send)
      AshOban.run_trigger(letter, trigger, later(letter.email, tenant: site_id))
      {:ok, letter}
    end)
  end

  defp later(email, opts) do
    case Moments.wait(email) do
      0 -> opts
      seconds -> Keyword.put(opts, :schedule_in, seconds)
    end
  end
end
