# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Flow do
  @moduledoc """
  Which steps the orders of a store go through (`MishkaCommerce.Orders.FlowStep`), and in which order: the core's five, those of
  the plugins that are on, and the store's own.

      Flow.steps(site_id)
      #=> [%FlowStep{key: "placed", label: "Placed"}, %FlowStep{key: "paid"}, ...]

  A store has its core steps from the first call, and a plugin's from the first call after the plugin is on, after the step
  the plugin names. Nothing else writes them.

  Whoever changes the order of the steps, or a name, holds the flow of the store while they do (`alone/2`), so two people at
  once leave one order with no gap and no name twice.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias AshPostgres.DataLayer.Info
  alias MishkaCommerce.Orders.FlowStep
  alias MishkaCommerce.Plugin.FlowStep, as: Kind
  alias MishkaCommerce.Plugins

  @core [
    %{key: "placed", who: "buyer", target_hours: 0, icon: "cart"},
    %{key: "paid", who: "provider", target_hours: 1, icon: "card"},
    %{key: "packed", who: "packing", target_hours: 24, icon: "box"},
    %{key: "shipped", who: "courier", target_hours: 24, icon: "truck"},
    %{key: "delivered", who: "courier", target_hours: 96, icon: "home"}
  ]
  @core_keys Enum.map(@core, & &1.key)
  @teams ~w(buyer provider warehouse packing support courier nobody)
  @most 20

  @doc "The keys of the steps every store has, in their order."
  @spec core() :: [String.t()]
  def core, do: @core_keys

  @doc "Who can do a step, by the word that is kept. A plugin may name others."
  @spec teams() :: [String.t()]
  def teams, do: @teams

  @doc "The most steps of its own a store has."
  @spec most() :: pos_integer()
  def most, do: @most

  @doc "What a core step is called, in the reader's language."
  @spec first_name(String.t()) :: String.t()
  def first_name("placed"), do: gettext("Placed")
  def first_name("paid"), do: gettext("Paid")
  def first_name("packed"), do: gettext("Packed")
  def first_name("shipped"), do: gettext("Shipped")
  def first_name("delivered"), do: gettext("Delivered")

  @doc "What brings an order to a core step, to end the sentence \"Reached when: ...\"."
  @spec reached_when(String.t()) :: String.t()
  def reached_when("placed"), do: gettext("the buyer places the order")
  def reached_when("paid"), do: gettext("the money arrives")
  def reached_when("packed"), do: gettext("the items are packed")
  def reached_when("shipped"), do: gettext("the courier has the parcel")
  def reached_when("delivered"), do: gettext("the parcel is with the buyer")

  @doc "The steps orders of the store go through now, first to last."
  @spec steps(String.t()) :: [FlowStep.t()]
  def steps(site_id), do: site_id |> all() |> Enum.filter(& &1.on?)

  @doc "Every step the store ever had, in order, those that are off among them (`on?`)."
  @spec all(String.t()) :: [FlowStep.t()]
  def all(site_id) do
    rows = read(site_id)
    if missing(rows, site_id) == [], do: rows, else: grown(site_id)
  end

  @doc "The steps of the store of `order`, for `MishkaCommerce.Orders.Helpers.Path`: those that are on, and the one it stands on."
  @spec steps_with(%{:site_id => String.t(), :step_key => String.t(), optional(atom()) => any()}) ::
          [FlowStep.t()]
  def steps_with(%{site_id: site_id, step_key: key}),
    do: site_id |> all() |> Enum.filter(&(&1.on? or &1.key == key))

  @doc "Runs `fun` while nobody else changes the steps of the store. Inside a transaction."
  @spec alone(String.t(), (-> answer)) :: answer when answer: term()
  def alone(site_id, fun) do
    Info.repo(FlowStep, :mutate).query!(
      "SELECT pg_advisory_xact_lock(hashtextextended($1, 0))",
      ["flow:" <> site_id]
    )

    fun.()
  end

  @doc "Gives the steps the places they stand in, counted from `first`."
  @spec place([FlowStep.t()], non_neg_integer()) :: :ok
  def place(steps, first \\ 0) do
    for {step, at} <- Enum.with_index(steps, first), step.position != at do
      Ash.update!(step, %{position: at},
        action: :system_place,
        tenant: step.site_id,
        authorize?: false
      )
    end

    :ok
  end

  @doc "The steps as they are in the table."
  @spec read(String.t()) :: [FlowStep.t()]
  def read(site_id) do
    FlowStep
    |> Ash.Query.sort(position: :asc, id: :asc)
    |> Ash.Query.load([:label, :first_label, :reached_when, :on?])
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp missing(rows, site_id) do
    had = MapSet.new(rows, & &1.key)
    core = for step <- @core, do: Map.merge(step, %{kind: :core, buyer_sees: true, after: nil})
    Enum.reject(core ++ of_plugins(site_id), &MapSet.member?(had, &1.key))
  end

  defp of_plugins(site_id) do
    for plugin <- Plugins.all(Kind, site_id), step = plugin.__contract_values__() do
      step
      |> Map.take([:key, :who, :target_hours, :icon, :buyer_sees, :after])
      |> Map.merge(%{kind: :plugin, first_name: step.label})
    end
  end

  defp grown(site_id) do
    {:ok, rows} =
      Ash.transaction(FlowStep, fn ->
        alone(site_id, fn ->
          rows = read(site_id)
          rows |> missing(site_id) |> Enum.reduce(rows, &seeded(&1, &2, site_id)) |> place()
          read(site_id)
        end)
      end)

    rows
  end

  defp seeded(step, rows, site_id) do
    row =
      FlowStep
      |> Ash.Changeset.for_create(:system_seed, Map.delete(step, :after),
        tenant: site_id,
        authorize?: false
      )
      |> Ash.create!()

    List.insert_at(rows, place_of(step, rows), row)
  end

  defp place_of(%{kind: :core}, rows), do: length(rows)

  defp place_of(%{after: key}, rows) do
    last = Enum.find_index(rows, &(&1.key == List.last(@core_keys)))
    paid = Enum.find_index(rows, &(&1.key == "paid"))
    named = Enum.find_index(rows, &(&1.key == key)) || last - 1
    named |> max(paid) |> min(last - 1) |> Kernel.+(1)
  end
end
