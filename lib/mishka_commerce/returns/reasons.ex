# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Reasons do
  @moduledoc """
  Why things come back. Commerce brings six reasons, each a plugin of `MishkaCommerce.Plugin.ReturnReason` a store may switch
  off. A store gives each its own words, icon and colour, and writes reasons of its own (`MishkaCommerce.Returns.ReasonRow`).

  A return keeps the words and whether the store was at fault as they were when it was asked for, so a later change rewrites no
  old one.
  """

  use GuardedStruct

  alias MishkaCommerce.Failure
  alias MishkaCommerce.Plugin.ReturnReason
  alias MishkaCommerce.Plugins
  alias MishkaCommerce.Returns.ReasonRow

  guardedstruct do
    field :key, String.t(), enforce: true
    field :label, String.t(), enforce: true

    field :buyer_text, String.t(),
      doc: "What the buyer reads in its place, unless the store gave it words of its own."

    field :icon, String.t(), default: "undo"
    field :tone, atom(), default: :info
    field :colour, String.t(), doc: "The colour the store gave it, before its tone."
    field :faulty, boolean(), default: false
    field :own, boolean(), default: false, doc: "Whether the store wrote it."
    field :hidden, boolean(), default: false, doc: "Whether buyers do not see it."
    field :plugin, module()
  end

  @doc "Every reason a buyer may choose now, in order: the plugins' ones as the store calls them, then its own."
  @spec all(String.t()) :: [t()]
  def all(site_id), do: site_id |> every() |> Enum.reject(& &1.hidden)

  @doc "All of them, with those the store hid from its buyers. For no store they are the ones the plugins bring."
  @spec every(String.t() | nil) :: [t()]
  def every(nil),
    do: for(plugin <- Plugins.installed(ReturnReason), do: built(plugin.info(), nil, plugin))

  def every(site_id) do
    rows = ReasonRow |> Ash.read!(tenant: site_id, authorize?: false) |> Map.new(&{&1.key, &1})

    brought =
      for plugin <- Plugins.all(ReturnReason, site_id),
          %{key: key} = info = plugin.info(),
          do: built(info, rows[key], plugin)

    own =
      for {_key, %{own: true} = row} <-
            Enum.sort_by(rows, &elem(&1, 1).inserted_at, DateTime),
          do: built(%{key: row.key, label: row.label}, row, nil)

    brought ++ own
  end

  @doc "The reason `key` of the store, or nil for one it does not take now."
  @spec find(String.t(), String.t()) :: t() | nil
  def find(key, site_id), do: site_id |> all() |> Enum.find(&(&1.key == key))

  @doc "Why its plugin does not take the line back for this reason, or nil. A plugin that fails refuses nothing."
  @spec refusal(t(), map(), String.t()) :: String.t() | nil
  def refusal(%{plugin: plugin}, line, site_id) do
    if plugin && function_exported?(plugin, :refuse, 2) do
      case plugin.refuse(line, site_id) do
        "" <> sentence -> sentence
        _it_may -> nil
      end
    end
  catch
    kind, reason ->
      Failure.log("The reason to send back #{inspect(plugin)}", kind, reason, __STACKTRACE__)
      nil
  end

  defp built(info, row, plugin) do
    said =
      if row,
        do: row |> Map.take([:label, :icon, :colour, :faulty, :hidden]) |> given(),
        else: %{}

    of_plugin = info |> Map.take([:key, :label, :buyer_text, :icon, :tone, :faulty]) |> given()

    {:ok, reason} =
      of_plugin
      |> Map.drop(if(said[:label], do: [:buyer_text], else: []))
      |> Map.merge(said)
      |> Map.merge(%{own: plugin == nil, plugin: plugin})
      |> given()
      |> builder()

    reason
  end

  defp given(facts), do: Map.reject(facts, fn {_name, value} -> is_nil(value) end)
end

defmodule MishkaCommerce.Returns.Reasons.Faulty do
  @moduledoc "Faulty: it does not work, or it is broken."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnReason,
    key: "faulty",
    label: gettext_noop("Faulty"),
    summary: gettext_noop("It does not work, or it is broken."),
    icon: "warn",
    tone: :bad,
    faulty: true,
    priority: 10
end

defmodule MishkaCommerce.Returns.Reasons.Damaged do
  @moduledoc "Damaged on the way: the courier broke it."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnReason,
    key: "damaged",
    label: gettext_noop("Damaged on the way"),
    summary: gettext_noop("The courier broke it."),
    icon: "box",
    tone: :bad,
    faulty: true,
    priority: 20
end

defmodule MishkaCommerce.Returns.Reasons.NotAsDescribed do
  @moduledoc "Not as described: it is not what the page of the product said."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnReason,
    key: "not_as_described",
    label: gettext_noop("Not as described"),
    summary: gettext_noop("It is not what the page of the product said."),
    icon: "tag",
    tone: :warn,
    priority: 30
end

defmodule MishkaCommerce.Returns.Reasons.Mistake do
  @moduledoc "Ordered by mistake: the wrong one, or one too many."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnReason,
    key: "mistake",
    label: gettext_noop("Ordered by mistake"),
    summary: gettext_noop("The wrong one, or one too many."),
    icon: "cart",
    tone: :info,
    priority: 40
end

defmodule MishkaCommerce.Returns.Reasons.ChangedMind do
  @moduledoc "Changed their mind: they do not want it any more."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnReason,
    key: "changed_mind",
    label: gettext_noop("Changed their mind"),
    summary: gettext_noop("They do not want it any more."),
    buyer_text: gettext_noop("I changed my mind"),
    icon: "undo",
    tone: :info,
    priority: 50
end

defmodule MishkaCommerce.Returns.Reasons.TooLate do
  @moduledoc "Came too late: it arrived when it was not needed any more."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnReason,
    key: "too_late",
    label: gettext_noop("Came too late"),
    summary: gettext_noop("It arrived when it was not needed any more."),
    buyer_text: gettext_noop("It came too late"),
    icon: "clock",
    tone: :warn,
    priority: 60
end
