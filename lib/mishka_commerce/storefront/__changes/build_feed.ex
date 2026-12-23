# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Changes.BuildFeed do
  @moduledoc "Builds the file of a feed before its row says so (`MishkaCommerce.Storefront.Feeds.build/1`)."

  use Ash.Resource.Change

  alias MishkaCommerce.Storefront.Feeds
  alias MishkaCommerce.Topics

  @impl true
  def change(changeset, _opts, _context),
    do: Ash.Changeset.before_transaction(changeset, &built/1)

  defp built(%{data: feed} = changeset) do
    facts =
      case Feeds.build(feed) do
        {:ok, facts} -> Map.put(facts, :failed, false)
        :error -> %{failed: true, built_at: DateTime.utc_now()}
      end

    changeset
    |> Ash.Changeset.force_change_attributes(facts)
    |> Ash.Changeset.after_transaction(fn _changeset, result ->
      Feeds.clean(result, feed)
      Topics.tell("plugins", :feed_built, feed.key, feed.site_id)
      result
    end)
  end
end
