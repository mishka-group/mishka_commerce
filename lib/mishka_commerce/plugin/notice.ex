# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Notice do
  @moduledoc """
  A plugin that hears a notice (`MishkaCommerce.Events.notices/0`, told with
  `MishkaCommerce.PluginRun.tell/3`), after it happened and was committed.

      defmodule MyShop.TellTheWarehouse do
        use MishkaCommerce.Plugin.Notice,
          on: MishkaCommerce.Events.order_paid(),
          key: "my_shop.tell_the_warehouse",
          label: "Tell the warehouse",
          summary: "Sends each paid order to the warehouse's own system."

        @impl true
        def heard(%{order: order}, site_id), do: MyShop.Warehouse.queue(order.id, site_id)
      end

  What it answers is not read, and a failure is logged and never undoes what happened. It runs in a
  process of its own, once, and is lost when the server stops: a plugin that must not miss a notice
  queues a job.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :on, String.t(),
      enforce: true,
      validator: {Events, :notice_field},
      doc: "The notice it hears."

    callback :heard, [payload :: map(), site_id :: String.t()], term(),
      doc: "Does what the plugin does with it. The answer is not read."
  end

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts) do
    quote do
      unquote(opts |> Keyword.fetch!(:on) |> Plugin.hook(opts))

      @impl MishkaInstaller.Event.Hook
      def call(payload) do
        heard(payload, payload.site_id)
        {:reply, payload}
      end
    end
  end
end
