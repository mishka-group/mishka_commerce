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

  require Ash.Query

  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCmsCore.Runtime.{Translation, Translations}
  alias MishkaCommerce.Mail.Letter
  alias MishkaCommerce.Test.World

  @doc "Runs the jobs that wait, those they write too and those due in the next minutes, as the queue of a host would."
  @spec mails_go(World.t()) :: World.t()
  def mails_go(world) do
    soon = DateTime.add(DateTime.utc_now(), 2, :minute)
    Oban.drain_queue(queue: :commerce, with_recursion: true, with_scheduled: soon)
    world
  end

  @doc "Writes `%{key => text}` in `language` for the current store, as somebody would on the CMS page Translations."
  @spec translates(World.t(), String.t(), %{String.t() => String.t()}) :: World.t()
  def translates(world, language, words) do
    :ok = world |> World.site_id() |> translate(language, words)
    world
  end

  @doc "`translates/3` for a site by its id. The site has to have the language."
  @spec translate(String.t(), String.t(), %{String.t() => String.t()}) :: :ok
  def translate(site_id, language, words) do
    keys = Map.keys(words)
    :ok = Translations.register(site_id, keys)

    rows =
      Translation
      |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
      |> Ash.Query.filter(site_id == ^site_id and language == ^language and key in ^keys)
      |> Ash.read!(page: false, authorize?: false)

    if length(rows) != length(keys), do: raise("the site has no #{language}")
    Enum.each(rows, &fill(&1, words[&1.key]))
  end

  defp fill(row, text) do
    %{value: value} =
      row
      |> Ash.Changeset.for_update(:master_update, %{value: text}, authorize?: false)
      |> Ash.update!(authorize?: false)

    TranslationsState.put(row.site_id, row.language, row.key, value)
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
