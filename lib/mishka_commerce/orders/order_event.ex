# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.OrderEvent do
  @moduledoc """
  One thing that happened to an order: which, when, and who did it. The rows are only ever added, by the action that did the
  thing and in its transaction (`MishkaCommerce.Orders.Changes.Happened`), so every move is written once.

  A `:step` keeps the step it reached and the one before it, and how long the order waited for it. The times a step really
  takes are counted from these (`MishkaCommerce.Orders.Changes.Measure`).

  `by` says what did it when no person of the store did: `:buyer`, `:money`, `:system`. An `actor_id` is always one of the
  store's people. `words` is what a person of the store wrote: the reason of a hold, a note. It is never told to a buyer or to
  a plugin, and no log has it.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.OrderPolicies,
      MishkaCommerce.Orders.Fragments.OfOrder,
      MishkaCommerce.Orders.Fragments.EventList
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Orders.Calculations.StepLabel
  alias MishkaCommerce.Orders.Changes.{OfThisStore, TellsNamed}
  alias MishkaCommerce.Orders.Order
  alias MishkaCommerce.Resources.Calculations.DoneBy

  @kinds [:placed, :money, :step, :step_back, :hold, :release] ++
           [
             :goes_on_unpaid,
             :cancelled,
             :note,
             :changed,
             :risk_answered,
             :look_again,
             :parcel,
             :return
           ]
  @doers [:person, :buyer, :money, :system]
  @needed dgettext_noop("errors", "is required")

  postgres do
    table "mishka_commerce_order_events"

    references do
      reference :actor, on_delete: :nilify
    end

    custom_indexes do
      index [:order_id, :at]
      index [:site_id, :at]

      index [:site_id, :step_key, :at],
        name: "mishka_commerce_order_events_steps_index",
        where: "kind = 'step' AND NOT test"
    end
  end

  guardedstruct do
    auto_wire true

    sub_field :facts, :map do
      authorized_fields true
      field :payment_state, :string, derives: "validate(optional=[string, max_len=40])"
      field :paid, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :refunded, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :more_paid, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :more_refunded, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :sales, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :back, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :missing, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :credit, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :total, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :total_before, :map, validator: {MishkaCommerce.Amount, :kept_field}
      field :what, :string, derives: "validate(optional=[string, max_len=40])"
      field :parcel, :integer, derives: "validate(optional=[integer, min_len=1])"
      field :other, :string, derives: "validate(optional=[string, max_len=40])"
      field :no_discount, :string, derives: "validate(optional=[string, max_len=300])"
    end
  end

  actions do
    read :of_order do
      description "What happened to one order, the newest first."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(order_id == ^arg(:order_id))
      prepare build(sort: [at: :desc, id: :desc], load: [:done_by])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :write_note do
      description "A note of a person of the store, for the others."
      accept [:order_id, :words]
      validate {TenantContext, require_master: false}
      validate present(:words), message: @needed
      validate string_length(:words, max: 400)
      change OfThisStore
      change TellsNamed
      change set_attribute(:kind, :note)
      change set_attribute(:by, :person)
      change set_attribute(:actor_id, actor(:id))
    end

    create :system_write do
      primary? true

      accept [
        :order_id,
        :kind,
        :by,
        :actor_id,
        :step_key,
        :from_step_key,
        :waited_seconds,
        :age_seconds,
        :words,
        :facts,
        :test,
        :at
      ]
    end
  end

  policies do
    policy action(:system_write) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish :write_note, ["area", "orders", "changed"], transform: &__MODULE__.of_order/1
  end

  attributes do
    attribute :kind, :atom, allow_nil?: false, public?: true, constraints: [one_of: @kinds]

    attribute :by, :atom do
      allow_nil? false
      public? true
      constraints one_of: @doers
    end

    attribute :step_key, :string, public?: true, constraints: [max_length: 60]
    attribute :from_step_key, :string, public?: true, constraints: [max_length: 60]

    attribute :waited_seconds, :integer do
      public? true
      description "How long the order stood at the step before."
    end

    attribute :age_seconds, :integer do
      public? true
      description "How long after the order was placed."
    end

    attribute :words, :string, public?: true, constraints: [max_length: 2000]
    attribute :facts, :map, allow_nil?: false, default: %{}, public?: true

    attribute :test, :boolean do
      allow_nil? false
      default false
      public? true
      description "Of a test order, so no figure counts it."
    end

    attribute :at, :utc_datetime_usec do
      allow_nil? false
      default &DateTime.utc_now/0
      public? true
    end
  end

  relationships do
    belongs_to :actor, User do
      domain MishkaCmsCore.Accounts
      attribute_public? true
    end
  end

  calculations do
    calculate :step_label, :string, StepLabel do
      public? true
      description "What the store calls the step it is about."
    end

    calculate :done_by, :term, {DoneBy, of: :actor_id} do
      public? true
      description "Who did it, as far as the reader may know."
    end
  end

  @doc "What can happen."
  @spec kinds() :: [atom()]
  def kinds, do: @kinds

  @doc "The page of an order hears of a note by the order's id."
  @spec of_order(Ash.Notifier.Notification.t()) :: Ash.Notifier.Notification.t()
  def of_order(%{data: %{order_id: id, site_id: site_id}} = heard),
    do: %{heard | resource: Order, data: struct(Order, id: id, site_id: site_id), changeset: nil}
end
