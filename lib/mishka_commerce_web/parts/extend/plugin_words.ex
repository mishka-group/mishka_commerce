# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.PluginWords do
  @moduledoc """
  What Extend and One plugin say of a plugin (`MishkaCommerce.Extend.PluginRow`): where it joins, whether it is on, how its runs
  went, and the options of its settings form.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Extend.{Health, Installed, PluginRow, Points}
  alias MishkaCommerceWeb.Design
  alias MishkaCommerceWeb.FieldTypes.StructFields
  alias MishkaCommerceWeb.Shared.Pages

  @path "/admin/dashboard/commerce/extend"
  @chips 6

  @doc "The page of the plugin `key`."
  @spec path(String.t()) :: String.t()
  def path(key), do: @path <> "/" <> URI.encode_www_form(key)

  @doc "The line of a plugin on Extend."
  @spec entry(PluginRow.t(), map()) :: map()
  def entry(row, _state) do
    chips = for part <- Enum.uniq_by(row.parts, &{&1.event, &1.label}), do: chip(part)

    %{
      name: row.name,
      mark: row.mark,
      summary: row.summary,
      by: row.maker,
      version: row.version,
      pill: pill(row),
      chips: Enum.take(chips, @chips),
      more: length(chips) - @chips,
      note: note(row)
    }
  end

  defp chip(part), do: %{kind: Points.words(part.event), name: part.label, tip: part.summary}

  @doc "How the plugin stands, for the pill beside its name."
  @spec pill(PluginRow.t()) :: map()
  def pill(%{started: false}), do: Design.pill(:bad, gettext("Not started"))

  def pill(row) do
    cond do
      Health.failing?(row.health) -> Design.pill(:bad, gettext("Look at it"))
      PluginRow.on_somewhere?(row) -> Design.pill(:ok, gettext("On"))
      true -> Design.pill(:mute, gettext("Off"))
    end
  end

  @doc "Why its switch does not turn, or nothing."
  @spec note(PluginRow.t()) :: String.t() | nil
  def note(%{started: false}),
    do:
      gettext(
        "It is installed and was not started, so none of its parts is there. The log of the server says why."
      )

  def note(%{switch: false}),
    do:
      gettext(
        "It joins with a plain hook of its own, so it runs for every store and has no switch."
      )

  def note(%{always_on: true}), do: gettext("It stays on: another part of the shop stands on it.")
  def note(_free), do: nil

  @doc "The switches of a row, one for each store the reader sees."
  @spec switches(PluginRow.t()) :: [map()]
  def switches(row) do
    several? = match?([_one, _another | _rest], row.stores)

    for store <- row.stores do
      %{
        id: row.id,
        site_id: store.site_id,
        name: if(several?, do: store.name, else: on_words(store.on)),
        on: store.on,
        label: gettext("{$plugin} in {$store}", plugin: row.name, store: store.name),
        locked: note(row)
      }
    end
  end

  defp on_words(true), do: gettext("On")
  defp on_words(false), do: gettext("Off")

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty,
    do:
      gettext(
        "A plugin is a package of the site. Once it is installed it stands here, with a switch for each store."
      )

  @doc "The options of the settings of a plugin (`MishkaCommerce.Extend.PluginSettings`), which its struct says."
  @spec settings(map()) :: keyword()
  def settings(state) do
    case plugin(state) && Installed.settings(plugin(state)) do
      nil -> [struct: MishkaCommerce.Extend.NoSettings]
      struct -> StructFields.options(state, :values, struct: struct)
    end
  end

  defp plugin(%{form: %{data: %{plugin: "" <> key}}}), do: key
  defp plugin(%{defaults: %{plugin: "" <> key}}), do: key
  defp plugin(%{field_values: %{plugin: "" <> key}}), do: key
  defp plugin(_no_plugin), do: nil

  @doc "The runs of thirty days in words: how many failed of how many."
  @spec failed_of(%{:failed => integer(), :runs => integer(), optional(atom()) => term()}) ::
          String.t()
  def failed_of(%{runs: 0}), do: gettext("No run yet")

  def failed_of(%{failed: failed, runs: runs}),
    do:
      gettext("{$failed} of {$runs}",
        failed: failed,
        runs: runs
      )

  @doc "How long a run takes on average."
  @spec took(float() | nil) :: String.t()
  def took(nil), do: gettext("Not measured")
  def took(ms) when ms >= 1000, do: gettext("{$seconds} s", seconds: number(ms / 1000))
  def took(ms) when ms < 0.1, do: gettext("under {$milliseconds} ms", milliseconds: number(0.1))
  def took(ms), do: gettext("{$milliseconds} ms", milliseconds: number(ms))

  defp number(value) when value >= 10, do: value |> round() |> Localized.number()
  defp number(value), do: value |> Float.round(1) |> Localized.number()

  @doc "A part in a hundred, with two decimals while it is small."
  @spec share(float()) :: String.t()
  def share(share),
    do:
      gettext("{$percent}%",
        percent: Localized.number(Float.round(share / 1, if(share < 1, do: 2, else: 1)))
      )

  @doc "How many plugins."
  @spec plugins(non_neg_integer()) :: String.t()
  def plugins(count) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} plugin}}\n* {{{$count} plugins}}",
      count: count
    )
  end

  @doc "How many of `all` plugins are off, in words."
  @spec off_of(non_neg_integer(), non_neg_integer()) :: String.t()
  def off_of(_off, 0), do: gettext("none is installed yet")
  def off_of(0, _all), do: gettext("every one is on")
  def off_of(off, _all), do: gettext("{$plugins} off", plugins: plugins(off))

  @doc "How many places of the pages, and how many moments of the server."
  @spec joins(PluginRow.t()) :: String.t()
  def joins(row) do
    {places, events} = Enum.split_with(row.parts, &(&1.sort == :place))

    gettext("{$places} and {$events}",
      places:
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} place}}\n* {{{$count} places}}",
          count: count(places)
        ),
      events:
        gettext(
          ".input {$count :number}\n.match $count\none {{{$count} event}}\n* {{{$count} events}}",
          count: count(events)
        )
    )
  end

  @doc "How many different names some parts join at."
  @spec count([Installed.part()]) :: non_neg_integer()
  def count(parts), do: parts |> Enum.uniq_by(& &1.event) |> length()

  @doc "Where the page of a place is, or nothing."
  @spec page(String.t()) :: String.t() | nil
  def page(place) do
    with {:ok, %{page: page}} <- MishkaCommerce.Events.place(place),
         "/admin/dashboard" <> rest <- Points.page_path(page) do
      Pages.path(rest)
    else
      _none -> nil
    end
  end
end
