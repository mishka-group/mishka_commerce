# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Mail do
  @moduledoc """
  The verbs of a test about emails (`MishkaCommerce.Test.World`). Nothing leaves: the mailer of a test keeps what it got
  (`Swoosh.TestAssertions`).

      import MishkaCommerce.Test.Mail

      world()
      |> store(:kiln)
      |> sold(:mug, language: "es")
      |> mails_go()
      |> letters("confirm")
  """

  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Test.World

  @doc "Runs the jobs that wait, those they write too and those due in the next minutes, as the queue of a host would."
  @spec mails_go(World.t()) :: World.t()
  def mails_go(world) do
    soon = DateTime.add(DateTime.utc_now(), 2, :minute)
    Oban.drain_queue(queue: :commerce, with_recursion: true, with_scheduled: soon)
    world
  end

  @doc "The letters of the current store, the first one first, or those of one email."
  @spec letters(World.t(), String.t() | nil) :: [struct()]
  def letters(world, email \\ nil) do
    Letter
    |> Ash.Query.sort(inserted_at: :asc, id: :asc)
    |> Ash.read!(tenant: World.site_id(world), authorize?: false)
    |> Enum.filter(&(email in [nil, &1.email]))
  end
end
