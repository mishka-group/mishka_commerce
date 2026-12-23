# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Templates.Columns.Person do
  @moduledoc """
  Somebody: the first letters of their name in a round mark, the name, and one muted line. The value is the
  name; `extra` names where the rest is read from, each a field or `{module, function}` of the record:

    * `sub` - the line under it, such as the email
    * `also` - the name in their own script, beside it
    * `faded` - whether they no longer buy, which draws the row's name pale
  """

  @behaviour MishkaGervaz.Table.Behaviours.ColumnType
  use Phoenix.Component

  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.Templates.Columns.Extra

  @tones [:info, :ok, :warn, :bad, :blue]

  @impl true
  def render(value, column, record, _ui) do
    assigns = %{
      __changed__: nil,
      name: value || "",
      tone: tone(value),
      sub: Extra.read(column, :sub, record),
      also: Extra.read(column, :also, record),
      faded: Extra.read(column, :faded, record) == true
    }

    ~H"""
    <span class={["flex min-w-0 items-center gap-2.5", @faded && "opacity-55"]}>
      <Components.avatar name={@name} tone={(@faded && :mute) || @tone} size={32} />
      <span class="min-w-0">
        <span class="block truncate text-[12.5px] font-bold text-[#17161a]">
          <bdi>{@name}</bdi><span :if={@also} class="ms-1.5 font-medium text-[#6f6d68]"><bdi>{@also}</bdi></span>
        </span>
        <span
          :if={@sub}
          class="block truncate text-[11px] font-medium text-[#6f6d68] max-[980px]:whitespace-normal"
        >
          <bdi>{@sub}</bdi>
        </span>
      </span>
    </span>
    """
  end

  @doc "The colour of a person's mark: the same for a name on every page."
  @spec tone(String.t() | nil) :: atom()
  def tone(name), do: Enum.at(@tones, :erlang.phash2(name, length(@tones)))
end
