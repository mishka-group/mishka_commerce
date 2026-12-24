# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Rules do
  @moduledoc """
  The return rules of a store, as its buyers read them: how many days they have, who pays the way back, and what they may choose.
  Each is a setting of `MishkaCommerce.Settings`, `commerce.returns.<name>`.

  The days are for buyers. A person of the store may still take something back later: the page of the return says that it is late.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Settings, as: Definitions
  alias MishkaCommerce.Settings

  @permission ["admin:api:commerce:return", "admin:dashboard:commerce:return"]
  @switches [:buyer_pays, :restock, :approve, :shop, :keep, :credit]

  @doc "The names of the rules that are switches."
  @spec switches() :: [atom()]
  def switches, do: @switches

  @doc "The setting a rule is kept in."
  @spec key(atom()) :: String.t()
  def key(name) when name in [:days, :cost | @switches], do: "commerce.returns.#{name}"

  @doc "What a rule is called, and the line of help under it."
  @spec words(atom()) :: %{title: String.t(), help: String.t()}
  def words(name) do
    %{label: label, description: description} = Enum.find(settings(), &(&1.key == key(name)))
    %{title: Definitions.text(label), help: Definitions.text(description)}
  end

  @doc "Whether the rule is on in the store."
  @spec on?(atom(), String.t()) :: boolean()
  def on?(name, site_id) when name in @switches, do: Settings.get(key(name), site_id) == true

  @doc "How many days after the delivery a buyer may ask. 0 when the store takes nothing back."
  @spec days(String.t()) :: non_neg_integer()
  def days(site_id), do: Settings.get(key(:days), site_id)

  @doc "What a buyer can get, in the order it is offered."
  @spec wants(String.t()) :: [atom()]
  def wants(site_id),
    do: [:money, :another] ++ if(on?(:credit, site_id), do: [:credit], else: [])

  @doc "The settings of the area."
  @spec settings() :: [MishkaCmsCore.Settings.definition()]
  def settings do
    [
      Settings.define(key(:days), :integer,
        default: 30,
        min: 0,
        max: 365,
        unit: gettext_noop("days"),
        permission: @permission,
        label: gettext_noop("Days to ask for a return"),
        description:
          gettext_noop(
            "Counted from the delivery. 0 means no returns, where the law allows that."
          )
      ),
      switch(
        :buyer_pays,
        false,
        gettext_noop("The buyer pays the postage back"),
        gettext_noop("Unless it was faulty or damaged. Off means the store pays, always.")
      ),
      Settings.define(key(:cost), :integer,
        default: 5,
        min: 0,
        max: 1000,
        permission: @permission,
        label: gettext_noop("What the way back costs the buyer"),
        description:
          gettext_noop(
            "In the money of the store. It is taken off the refund when the buyer pays the postage. You can write another amount on each return."
          )
      ),
      switch(
        :restock,
        true,
        gettext_noop("Put it back on the shelf by itself"),
        gettext_noop("When it comes back and was not faulty or damaged, it is for sale again.")
      ),
      switch(
        :approve,
        false,
        gettext_noop("Approve by itself"),
        gettext_noop("A return asked for in time gets its yes without waiting for you.")
      ),
      switch(
        :shop,
        true,
        gettext_noop("Bring it to the shop"),
        gettext_noop("In a store with a pickup place. No label and no postage.")
      ),
      switch(
        :keep,
        true,
        gettext_noop("Keep it, no need to send it back"),
        gettext_noop("The buyer gets the money and keeps it.")
      ),
      switch(
        :credit,
        true,
        gettext_noop("Store credit in place of money"),
        gettext_noop("The buyer pays with it at a next order. No money leaves the store.")
      )
    ]
  end

  defp switch(name, default, label, description) do
    Settings.define(key(name), :boolean,
      default: default,
      permission: @permission,
      label: label,
      description: description
    )
  end
end
