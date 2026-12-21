# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Question do
  @moduledoc """
  A plugin that answers a question Commerce asks before it does something
  (`MishkaCommerce.Events.questions/0`, asked with `MishkaCommerce.PluginRun.ask/4`).

      defmodule MyShop.NoPoBoxes do
        use MishkaCommerce.Plugin.Question,
          on: MishkaCommerce.Events.order_before_place(),
          key: "my_shop.no_po_boxes",
          label: "No PO boxes",
          summary: "Refuses an order that ships to a PO box."

        @impl true
        def ask(%{order: order} = payload, _site_id) do
          case MyShop.po_box?(order.ship_to) do
            true -> {:refuse, gettext("We cannot ship to a PO box.")}
            false -> {:ok, payload}
          end
        end
      end

  `{:ok, payload}` lets it go on. Of the payload only what the question says may change is read
  (`MishkaCommerce.Events.changes/1`), and the next plugin is given it. `{:refuse, sentence}` stops it,
  and the sentence, already translated, is what the person reads. A plugin that raises, exits, answers
  anything else or takes too long refuses too: a question fails closed. So it must be fast and write
  nothing.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Plugin}

  guardedstruct using: {__MODULE__, :joins} do
    field :on, String.t(),
      enforce: true,
      validator: {Events, :question_field},
      doc: "The question it answers."

    callback :ask,
             [payload :: map(), site_id :: String.t()],
             {:ok, map()} | {:refuse, String.t()},
             doc: "Lets it go on with the payload, or refuses with a sentence."
  end

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts) do
    quote do
      unquote(opts |> Keyword.fetch!(:on) |> Plugin.hook(opts))

      @impl MishkaInstaller.Event.Hook
      def call(payload), do: unquote(__MODULE__).reply(ask(payload, payload.site_id), payload)
    end
  end

  # What `ask` answered, as a hook answers. `MishkaCommerce.PluginRun` judges it.
  @doc false
  @spec reply(term(), map()) :: {:reply, term()} | {:reply, :halt, map()} | :wrong_reply
  def reply({:ok, answered}, _payload), do: {:reply, answered}
  def reply({:refuse, why}, payload), do: {:reply, :halt, Map.put(payload, :refuse, why)}
  def reply(_other, _payload), do: :wrong_reply
end
