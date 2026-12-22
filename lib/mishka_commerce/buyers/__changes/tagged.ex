# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.Tagged do
  @moduledoc """
  Adds the argument `tag` to a customer's tags (`way: :add`), or takes it off (`way: :remove`), on the tags as
  they are now: it comes after `MishkaCommerce.Buyers.Changes.StillHere`, which holds the row. A tag that is
  there already, in whatever letters, is not added twice.

  The row of the caller may be older than the held one, so the change starts from the tags of the held one: Ash
  writes nothing for a value the row it was given has already.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Helpers

  @longest 24
  @most 20

  @impl true
  def init(opts) do
    if opts[:way] in [:add, :remove],
      do: {:ok, opts},
      else: {:error, "Tagged needs the :way, :add or :remove"}
  end

  @impl true
  def change(changeset, opts, _context) do
    tag = changeset |> Changeset.get_argument(:tag) |> to_string() |> Helpers.tag()

    case problem(tag) do
      nil -> Changeset.before_action(changeset, &tagged(&1, tag, opts[:way]))
      message -> Changeset.add_error(changeset, field: :tag, message: message)
    end
  end

  @doc "What is wrong with a tag, or nil."
  @spec problem(String.t()) :: String.t() | nil
  def problem(""), do: dgettext_noop("errors", "is required")

  def problem(tag) do
    cond do
      String.length(tag) > @longest ->
        dgettext_noop("errors", "has 24 letters at most")

      Helpers.parted?(tag) ->
        dgettext_noop("errors", "is one tag at a time, without commas")

      true ->
        nil
    end
  end

  defp tagged(%{valid?: false} = changeset, _tag, _way), do: changeset

  defp tagged(%{context: %{now: %{tags: tags}}, data: data} = changeset, tag, way) do
    rest = Enum.reject(tags, &Helpers.same_tag?(&1, tag))
    put(%{changeset | data: %{data | tags: tags}}, tags, rest, tag, way)
  end

  defp put(changeset, _tags, rest, _tag, :remove),
    do: Changeset.force_change_attribute(changeset, :tags, rest)

  defp put(changeset, tags, rest, _tag, :add) when length(rest) < length(tags), do: changeset

  defp put(changeset, tags, _rest, _tag, :add) when length(tags) >= @most do
    Changeset.add_error(changeset,
      field: :tag,
      message: dgettext_noop("errors", "is one too many: a customer has 20 at most")
    )
  end

  defp put(changeset, tags, _rest, tag, :add),
    do: Changeset.force_change_attribute(changeset, :tags, tags ++ [tag])
end
