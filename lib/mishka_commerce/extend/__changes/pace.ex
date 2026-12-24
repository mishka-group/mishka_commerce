# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Changes.Pace do
  @moduledoc """
  Lets a store press a button so often a minute and no more, since the jobs behind it are shared by every store:

      change {Pace, name: "test", most: 10}

  A press too many is refused with a sentence before anything is written. It is counted on this server alone, like the tries to sign
  in (`MishkaCmsCore.Runtime.States.RateLimitState`).
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCmsCore.Runtime.States.RateLimitState

  @minute 60_000

  @impl true
  def init(opts) do
    if is_binary(opts[:name]) and is_integer(opts[:most]),
      do: {:ok, opts},
      else: {:error, "Pace needs the :name of what is counted, and the :most of it in a minute"}
  end

  @impl true
  def change(changeset, opts, _context),
    do: Changeset.before_action(changeset, &counted(&1, opts), prepend?: true)

  defp counted(%{tenant: site_id} = changeset, opts) do
    case RateLimitState.hit("commerce_hooks:#{opts[:name]}:#{site_id}", @minute, opts[:most]) do
      {:allow, _count} ->
        changeset

      {:deny, _wait} ->
        Changeset.add_error(changeset,
          field: :id,
          message: dgettext("errors", "That was a lot at once. Try again in a minute.")
        )
    end
  end
end
