# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.GiftCard do
  @moduledoc "A plugin's resource in the store's history, with a sentence for one of its two actions."

  use Ash.Resource, domain: nil, extensions: [AshEvents.Events]

  @behaviour MishkaCommerce.Store.Told

  events do
    event_log MishkaCommerce.EventLog
  end

  actions do
    defaults [:read, create: [:name], update: [:name]]
  end

  attributes do
    uuid_primary_key :id
    attribute :name, :string, public?: true
  end

  @impl true
  def told(:create, _data, name), do: "A gift card for #{name} was made"
  def told(_other, _data, _name), do: nil

  @impl true
  def told_in, do: "Gift cards"
end
