# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Numbers.Need do
  @moduledoc """
  One line of "Needs you": what waits, how many of it, and the page that settles it (`MishkaCommerce.Numbers.Needs`).
  """

  use GuardedStruct

  alias MishkaCmsCore.Layouts.TopbarNeeds

  guardedstruct do
    field :id, String.t(), enforce: true, derives: "validate(string, not_empty, max_len=80)"

    field :title, String.t(),
      enforce: true,
      derives: "validate(string, not_empty)",
      doc: "What waits, in the reader's language."

    field :count, integer(), default: 1, derives: "validate(integer)"
    field :detail, String.t(), derives: "validate(string)", doc: "The line under the title."

    field :link, String.t(),
      enforce: true,
      validator: {__MODULE__, :link_field},
      doc: "The page that settles it, a path of this app."

    field :icon, String.t(), default: "alert", derives: "validate(string)"

    field :tone, atom(),
      default: :warn,
      derives: "validate(enum=Atom[bad::warn::info])",
      doc: "How much it presses."

    field :priority, integer(),
      default: 50,
      derives: "validate(integer)",
      doc: "Where it stands among the others, low first."
  end

  @doc "A guarded_struct validator: the field is a path of this app."
  @spec link_field(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def link_field(field, link) do
    case TopbarNeeds.local_path(link) do
      nil -> {:error, field, "is no path of this app"}
      path -> {:ok, field, path}
    end
  end
end
