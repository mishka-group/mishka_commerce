# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.FlowStep do
  @moduledoc """
  A step a plugin adds to the flow of a store's orders, such as Picked of a warehouse. It joins the flow after the step it
  names, once its plugin is on, and leaves it with the plugin. The store may rename it, say who does it and how long it
  may take, and not move or delete it.

      defmodule MyShop.Picked do
        use MishkaCommerce.Plugin.FlowStep,
          key: "my_shop.picked",
          label: "Picked",
          summary: "The goods are off the shelf.",
          after: "paid",
          who: "warehouse",
          target_hours: 4,
          reached_when: "the goods are off the shelf",
          buyer_sees: false

        @impl true
        def ready(order, site_id) do
          if MyShop.Lists.closed?(order.id, site_id),
            do: :ok,
            else: {:refuse, "The picking list of this order is still open."}
        end
      end

  `use MishkaCommerce.Test.FlowStepCase, plugin: MyShop.Picked` proves one.

  `ready/2` is asked before an order reaches the step, whoever moves it, in a process of its own with a limit. One that raises, is
  slow or answers anything else refuses, with a sentence that names the plugin: an order is never told it is picked when
  nobody knows. Without it, every order may. What a plugin does once an order reached a step hears
  `commerce:order:step_done` (`MishkaCommerce.Plugin.Notice`).
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Events, Failure, Plugin, PluginRun, Plugins}
  alias MishkaCommerce.Orders.Facts
  alias MishkaGervaz.Messages

  @limit 2_000

  guardedstruct using: {__MODULE__, :joins} do
    field :after, String.t(),
      default: "paid",
      derives: "validate(string, not_empty, max_len=60)",
      doc: "The key of the step it comes after: `paid`, `packed`, `shipped`, or another plugin's."

    field :who, String.t(),
      default: "nobody",
      derives: "validate(string, not_empty, max_len=60)",
      doc:
        "Who does it: `warehouse`, `packing`, `support`, `courier`, `nobody` for what happens by itself, or a word of its own."

    field :target_hours, integer(),
      default: 0,
      derives: "validate(integer, min_len=0, max_len=720)",
      doc: "How long an order may wait for it, until the store says otherwise. 0 is no target."

    field :buyer_sees, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc:
        "Whether the buyer sees it where they follow their order, until the store says otherwise."

    field :icon, String.t(), default: "list", doc: "The icon on its card."

    field :reached_when, String.t(),
      translate: true,
      doc:
        "What brings an order to it, to end the sentence \"Reached when: ...\". The page leaves the line out without it."

    callback :ready, [order :: Facts.t(), site_id :: String.t()], :ok | {:refuse, String.t()},
      doc: "Whether this order may reach the step now. Always, when not given.",
      optional: true
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.order_steps()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)

  @doc "Whether `order` may reach `step` as the plugin says whose step it is. Any other step may be reached."
  @spec ready(map(), Facts.t(), String.t(), pos_integer()) :: :ok | {:refuse, String.t()}
  def ready(step, order, site_id, limit \\ @limit)

  def ready(%{kind: :plugin, key: key}, order, site_id, limit) do
    with {:ok, plugin} <- Plugins.fetch(__MODULE__, key, site_id),
         true <- function_exported?(plugin, :ready, 2) do
      asked(plugin, order, site_id, limit)
    else
      _nobody_to_ask -> :ok
    end
  end

  def ready(_step, _order, _site_id, _limit), do: :ok

  defp asked(plugin, order, site_id, limit) do
    ask = Messages.in_caller_locale(fn -> Failure.guarded(plugin, :ready, [order, site_id]) end)
    task = Task.Supervisor.async_nolink(PluginRun.supervisor(), ask)

    case Task.yield(task, limit) || Task.shutdown(task, :brutal_kill) do
      {:ok, {:ok, :ok}} ->
        :ok

      {:ok, {:ok, {:refuse, "" <> _ = sentence}}} ->
        {:refuse, sentence}

      _failed ->
        {:refuse,
         gettext("{$plugin} did not say whether this order may go on, so it stays. Try again.",
           plugin: plugin.info().label
         )}
    end
  end
end
