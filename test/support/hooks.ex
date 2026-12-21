# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Hooks.Asked do
  @moduledoc """
  A question's plugin that does what the payload's `:do` says, so one module shows each way a plugin
  answers.
  """

  use MishkaCommerce.Plugin.Question,
    on: MishkaCommerce.Events.order_before_place(),
    key: "test.asked",
    label: "The asked plugin",
    summary: "Answers as the payload says.",
    priority: 10

  @impl true
  def ask(%{do: :refuse}, _site_id), do: {:refuse, "We do not sell this today."}
  def ask(%{do: :raise}, _site_id), do: raise("a bug in a plugin")
  def ask(%{do: :exit}, _site_id), do: exit(:a_dead_service)
  def ask(%{do: :wrong}, _site_id), do: :yes
  def ask(%{do: :empty_refusal}, _site_id), do: {:refuse, ""}
  def ask(%{do: :hang}, _site_id), do: receive(do: (:never -> :ok))

  def ask(%{do: :speak}, _site_id),
    do: {:refuse, Gettext.get_locale(MishkaCmsCore.Gettext)}

  def ask(payload, site_id), do: {:ok, Map.put(payload, :seen_by, site_id)}
end

defmodule MishkaCommerce.Test.Hooks.AskedNext do
  @moduledoc "A second plugin of the same question, which says what the first one gave it."

  use MishkaCommerce.Plugin.Question,
    on: MishkaCommerce.Events.order_before_place(),
    key: "test.asked_next",
    label: "The next plugin",
    summary: "Adds what it was given.",
    priority: 20

  @impl true
  def ask(payload, _site_id), do: {:ok, Map.put(payload, :next_saw, payload[:seen_by])}
end

defmodule MishkaCommerce.Test.Hooks.PlainRefusal do
  @moduledoc "Another package's plain hook on a question, with no contract of Commerce."

  use MishkaInstaller.Event.Hook, event: "commerce:order:before_place"

  @impl true
  def call(%{do: :plain} = payload), do: {:reply, Map.put(payload, :refuse, "Refused plainly.")}
  def call(payload), do: {:reply, payload}
end

defmodule MishkaCommerce.Test.Hooks.Heard do
  @moduledoc "A notice's plugin that tells the test what it heard, or fails as the payload says."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.order_paid(),
    key: "test.heard",
    label: "The hearing plugin",
    summary: "Tells the test.",
    priority: 20

  @impl true
  def heard(%{test: test} = payload, site_id), do: send(test, {:heard, payload[:order], site_id})
end

defmodule MishkaCommerce.Test.Hooks.HeardBadly do
  @moduledoc "A notice's plugin that comes first and fails as the payload says."

  use MishkaCommerce.Plugin.Notice,
    on: MishkaCommerce.Events.order_paid(),
    key: "test.heard_badly",
    label: "The failing plugin",
    summary: "Fails.",
    priority: 10

  @impl true
  def heard(%{fail: :raise}, _site_id), do: raise("a bug in a plugin")
  def heard(%{fail: :exit}, _site_id), do: exit(:a_dead_service)
  def heard(_payload, _site_id), do: :ok
end

defmodule MishkaCommerce.Test.Hooks.SideCard do
  @moduledoc "A card on the side of an order, for orders of the store it is asked about."

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.order_side(),
    key: "test.side_card",
    label: "Side card",
    summary: "A card beside an order.",
    render: {__MODULE__, :card},
    permissions: ["admin:dashboard:commerce:order"]

  @impl true
  def shown?(context), do: context[:hide] != true

  @doc false
  def card(assigns), do: assigns
end

defmodule MishkaCommerce.Test.Hooks.QuietCard do
  @moduledoc "A card a store has to switch on."

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.order_side(),
    key: "test.quiet_card",
    label: "Quiet card",
    summary: "A card that is off until a store wants it.",
    render: {MishkaCommerce.Test.Hooks.SideCard, :card},
    on_by_default: false
end

defmodule MishkaCommerce.Test.Kinds.Rate do
  @moduledoc "A plugin kind as an area writes one, on a list no area has filled yet."

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  guardedstruct using: {__MODULE__, :joins} do
    callback :quote, [cart :: map()], {:ok, integer()} | :none
  end

  @doc false
  def event, do: MishkaCommerce.Events.shipping_rates()

  @doc false
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end

defmodule MishkaCommerce.Test.Hooks.FlatRate do
  @moduledoc "A plugin of the test's kind."

  use MishkaCommerce.Test.Kinds.Rate,
    key: "test.flat",
    label: "Flat rate",
    summary: "One price.",
    priority: 20

  @impl true
  def quote(_cart), do: {:ok, 500}
end

defmodule MishkaCommerce.Test.Hooks.FreeRate do
  @moduledoc "Another plugin of the test's kind, before the first."

  use MishkaCommerce.Test.Kinds.Rate,
    key: "test.free",
    label: "Free delivery",
    summary: "No price.",
    priority: 10

  @impl true
  def quote(_cart), do: {:ok, 0}
end

defmodule MishkaCommerce.Test.Tells do
  @moduledoc "Code that tells a notice as Commerce does, for the discovery of events to find."

  alias MishkaCommerce.{Events, PluginRun}

  @doc false
  def paid(order, site_id), do: PluginRun.tell(Events.order_paid(), %{order: order}, site_id)
end
