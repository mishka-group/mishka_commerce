# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin do
  @moduledoc """
  How a plugin kind of Commerce is built. A kind is a `GuardedStruct.Contract` (a Spark DSL): a struct
  of what a plugin declares, plus the functions it must define. `use`-ing it makes the module a hook
  on the kind's mishka_installer event at the same time, so a plugin is one module with one `use`.

  A kind lives in `lib/mishka_commerce/plugin/<kind>.ex`:

      defmodule MishkaCommerce.Plugin.Rate do
        use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

        guardedstruct using: {__MODULE__, :joins} do
          callback :quote, [cart :: map(), settings :: map()], {:ok, map()} | :none
        end

        @doc "The event the plugins of this kind join."
        def event, do: MishkaCommerce.Events.shipping_rates()

        @doc false
        def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
      end

  and a plugin of it, in any extension:

      defmodule MyShop.ZoneRate do
        use MishkaCommerce.Plugin.Rate,
          key: "my_shop.zone_rate",
          label: "Rate by zone",
          summary: "One price for each part of the country."

        @impl true
        def quote(cart, settings), do: ...
      end

  which its application supervises like any mishka_installer plugin. `MishkaCommerce.Plugins` lists the
  ones that run and are on for a store. Nothing calls a plugin to find it.

  Three kinds serve every area: `MishkaCommerce.Plugin.Question` answers a `before_` question,
  `MishkaCommerce.Plugin.Notice` hears a notice, and `MishkaCommerce.Slot` draws a part on a page.
  """

  @doc """
  The code a kind's `use` adds to a plugin: a hook on `event` that hands the payload on untouched,
  since a list is read from the registry. `event` and `opts` are code, as written.
  """
  @spec joins(Macro.t(), keyword()) :: Macro.t()
  def joins(event, opts) do
    quote do
      unquote(hook(event, opts))

      @impl MishkaInstaller.Event.Hook
      def call(payload), do: {:reply, payload}
    end
  end

  @doc """
  The code that makes a plugin a hook on `event`, at the priority its `use` gives. The caller adds
  the `call`.
  """
  @spec hook(Macro.t(), keyword()) :: Macro.t()
  def hook(event, opts) do
    quote do
      use MishkaInstaller.Event.Hook,
        event: unquote(event),
        initial: %{priority: unquote(Keyword.get(opts, :priority, 100))}
    end
  end
end
