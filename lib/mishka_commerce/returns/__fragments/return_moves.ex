# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Fragments.ReturnMoves do
  @moduledoc """
  What is done to a return (`MishkaCommerce.Returns.Return`), and the job that goes on with money a stopped server left on its way.
  """

  use Spark.Dsl.Fragment,
    of: Ash.Resource,
    authorizers: [Ash.Policy.Authorizer],
    extensions: [AshOban]

  use Gettext, backend: MishkaCmsCore.Gettext

  import AshStateMachine.BuiltinChanges, only: [transition_state: 1]

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.{Events, Permissions}
  alias MishkaCommerce.Resources.Changes.{Ask, Tell}
  alias MishkaCommerce.Returns.Actions.{Settle, TakeBackAnother}
  alias MishkaCommerce.Returns.Changes.{Asked, Moves}
  alias MishkaCommerce.Returns.ReturnFacts

  @needed dgettext_noop("errors", "is required")
  @asked [:order_id, :reason, :words, :wants, :way_back]
  @pieces [
    min_length: 1,
    items: [
      fields: [
        line_id: [type: :uuid, allow_nil?: false],
        quantity: [type: :integer, allow_nil?: false, constraints: [min: 1]]
      ]
    ]
  ]

  oban do
    triggers do
      trigger :go_on do
        action :system_go_on
        read_action :system_of_all
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :settling and settling_at < ago(2, :minute))
        scheduler_cron "*/5 * * * *"
        queue :commerce
        max_attempts 5
        scheduler_module_name MishkaCommerce.Returns.Return.GoOnScheduler
        worker_module_name MishkaCommerce.Returns.Return.GoOnWorker
      end
    end
  end

  actions do
    read :of_order do
      description "The returns of one order, the newest first."
      argument :order_id, :uuid, allow_nil?: false
      filter expr(order_id == ^arg(:order_id))
      prepare build(sort: [asked_at: :desc, id: :desc])
    end

    read :system_of_all do
      description "The returns of every store, for the job."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    for {name, by} <- [ask: :person, system_ask: :buyer] do
      create name do
        description if by == :buyer,
                      do:
                        "A buyer asks to send pieces of their order back, inside the rules of the store.",
                      else: "Writes down what a buyer asks to send back."

        primary? by == :person
        accept @asked
        allow_nil_input [:reason, :wants, :way_back]
        argument :pieces, {:array, :map}, allow_nil?: false, constraints: @pieces
        if by == :person, do: validate({TenantContext, require_master: false})
        for field <- [:order_id, :reason], do: validate(present(field), message: @needed)
        change {Asked, by: by}
        change {Tell, notice: Events.return_asked(), payload: &ReturnFacts.payload/1}
      end
    end

    for {name, by_person?} <- [approve: true, system_approve: false] do
      update name do
        description "Says yes. The buyer is told how to send it back."
        require_atomic? false
        accept [:postage, :label_url]
        if by_person?, do: validate({TenantContext, require_master: false})

        change {Ask,
                question: Events.return_before_accept(), payload: &ReturnFacts.asked/2, on: :state}

        change {Moves, does: :approve}
      end
    end

    update :choose do
      description "Another way back, or something else for the buyer, while it is not settled."
      require_atomic? false
      accept [:wants, :way_back, :postage, :label_url]
      validate {TenantContext, require_master: false}
      change {Moves, does: :choose}
    end

    update :decline do
      description "Says no, with a reason the buyer reads. Final."
      require_atomic? false
      accept [:decline_reason]
      validate {TenantContext, require_master: false}
      validate present(:decline_reason), message: @needed
      change {Moves, does: :decline}
    end

    for {name, about} <- [
          take_back_approval: "Takes the yes back.",
          receive: "It came back. It is for sale again, or written off.",
          not_received: "Takes that back."
        ] do
      update name do
        description about
        require_atomic? false
        accept []
        validate {TenantContext, require_master: false}

        if name == :receive,
          do:
            argument(:restock, :boolean,
              description:
                "Whether it is for sale again. By the rules of the store when it is not given."
            )

        change {Moves, does: name}

        if name == :receive,
          do: change({Tell, notice: Events.return_received(), payload: &ReturnFacts.payload/1})
      end
    end

    action :settle, :struct do
      description "Gives the buyer what the return is for: the money, store credit, or another one. Final for the first two."
      constraints instance_of: MishkaCommerce.Returns.Return
      argument :return_id, :uuid, allow_nil?: false
      run Settle
    end

    action :take_back_another, :struct do
      description "Cancels the order that sends another one, while it did not leave, so the return waits to be settled again."
      constraints instance_of: MishkaCommerce.Returns.Return
      argument :return_id, :uuid, allow_nil?: false
      run TakeBackAnother
    end

    update :system_plan do
      description "Keeps how the money is given, before any of it moves."
      require_atomic? false
      accept [:plan, :settled_by_id]
      change transition_state(:settling)
      change set_attribute(:settling_at, &DateTime.utc_now/0)
      change set_attribute(:trouble, nil)
    end

    update :system_unplan do
      description "Nothing moved, so it waits to be settled again."
      require_atomic? false
      accept [:trouble]
      change transition_state(:received)

      for field <- [:plan, :settling_at, :settled_at, :settled_by_id, :given],
          do: change(set_attribute(field, nil))
    end

    update :system_trouble do
      description "Why the rest of the money did not go yet."
      accept [:trouble]
    end

    update :system_settled do
      description "The buyer has it."
      require_atomic? false
      accept [:given, :replacement_id, :settled_by_id]
      change transition_state(:settled)
      change set_attribute(:settled_at, &DateTime.utc_now/0)
      change set_attribute(:trouble, nil)
      change {Tell, news: &ReturnFacts.settled_news/1}
    end

    update :system_go_on do
      description "Goes on with money that a stopped server left on its way."
      require_atomic? false
      accept []
      change MishkaCommerce.Returns.Changes.GoesOn
    end
  end

  policies do
    bypass AshOban.Checks.AshObanInteraction do
      authorize_if always()
    end

    policy action([
             :system_ask,
             :system_approve,
             :system_of_all,
             :system_plan,
             :system_unplan,
             :system_trouble,
             :system_settled,
             :system_go_on
           ]) do
      forbid_if always()
    end

    policy action([:settle, :take_back_another]) do
      authorize_if {AccessPermissions, permissions: Permissions.names(:refund)}
    end
  end
end
