# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Ways do
  @moduledoc """
  How things come back. Commerce brings three ways, each a plugin of `MishkaCommerce.Plugin.ReturnWay`: with a label, to the shop
  in a store with a pickup place, and not at all.
  """

  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.ReturnWay

  @doc "What a buyer may choose now, in order. A plugin that fails when asked is left out."
  @spec offered(String.t()) :: [struct()]
  def offered(site_id) do
    for plugin <- Plugins.all(ReturnWay, site_id), offered?(plugin, site_id), do: plugin.info()
  end

  @doc "Every way that is installed, for no store."
  @spec all() :: [struct()]
  def all, do: for(plugin <- Plugins.installed(ReturnWay), do: plugin.info())

  @doc "Finds `key` also when it was switched off since, for an old return. Nil when its plugin is gone."
  @spec find(String.t()) :: struct() | nil
  def find(key) do
    Enum.find_value(Plugins.installed(ReturnWay), fn plugin ->
      if plugin.__contract_values__().key == key, do: plugin.info()
    end)
  end

  defp offered?(plugin, site_id) do
    not function_exported?(plugin, :offered?, 1) or plugin.offered?(site_id) == true
  catch
    kind, reason ->
      Failure.log("The way back #{inspect(plugin)}", kind, reason, __STACKTRACE__)
      false
  end
end

defmodule MishkaCommerce.Returns.Ways.Label do
  @moduledoc "The buyer sends it with the label you email."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnWay,
    key: "label",
    label: gettext_noop("With a return label"),
    summary: gettext_noop("The buyer sends it with the label you email."),
    buyer_text: gettext_noop("Print the label, put it on the box and hand it to the courier."),
    icon: "tag",
    labelled: true,
    priority: 10
end

defmodule MishkaCommerce.Returns.Ways.Shop do
  @moduledoc "The buyer brings it. No label and no postage."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnWay,
    key: "shop",
    label: gettext_noop("Bring it to the shop"),
    summary: gettext_noop("The buyer brings it. No label and no postage."),
    buyer_text: gettext_noop("Bring it to the shop in its opening hours. You need no label."),
    icon: "store",
    priority: 20

  alias MishkaCommerce.Delivery
  alias MishkaCommerce.Returns.Rules

  @impl true
  def offered?(site_id), do: Rules.on?(:shop, site_id) and Delivery.on?(:pickup, site_id)
end

defmodule MishkaCommerce.Returns.Ways.Keep do
  @moduledoc "Nothing comes back. For what is worth less than the postage."

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.ReturnWay,
    key: "keep",
    label: gettext_noop("Keep it"),
    summary: gettext_noop("Nothing comes back. For what is worth less than the postage."),
    buyer_text: gettext_noop("Keep it. You do not have to send anything back."),
    icon: "home",
    comes_back: false,
    priority: 30

  alias MishkaCommerce.Returns.Rules

  @impl true
  def offered?(site_id), do: Rules.on?(:keep, site_id)
end
