# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Happening do
  @moduledoc """
  Something that happened in a store and is still to be told: the one door for whoever must hear of it for sure, such as the
  webhooks (`MishkaCommerce.Extend.Telling`), the rules and Automation (ADR 0080).

  The row is written by `MishkaCommerce.Resources.Changes.Tell` **in the transaction of what it tells of**. So it is there when that
  is, and is gone with it when all of it is rolled back. Then the job `:hand` hands it to each listener
  (`c:MishkaCommerce.Area.listeners/0`) and deletes it. A server that stops in between finds the row as it starts again.

  ## A listener

      defmodule MyArea.Hears do
        @behaviour MishkaCommerce.Extend.Happening

        @impl true
        def waits?(event, site_id), do: anybody_for?(event, site_id)

        @impl true
        def happened(happening), do: open_a_row(happening)
      end

    * `waits?/2` is asked in the transaction, with the event and the store. When nobody waits, no row is written. Keep it to one
      quick question.
    * `happened/1` runs in the job. It is asked again when it, or another listener, answered `:error` or raised, so it can hear the
      same happening twice: write a row of your own that is unique by the happening's `id`, and do the slow work in a job of that
      row.

  ## What it says

  `event` is a name of `MishkaCommerce.Extend.Outward`, `record_id` the record it is about, `called` what a person calls that, and
  `facts` what was so at that moment and is not to be read later: the step and the one before, the state. There is no name, email or
  address in them. `by_rule` is the run of the rule that did it, if one did: a rule does not hear what a rule did
  (`MishkaCommerce.Custom.Rules`).

  One that nobody could take in eight tries is `:lost`: it is in the log, and is kept for 30 days.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshOban],
    fragments: [MishkaCommerce.Resources.Fragments.DeveloperPolicies]

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCommerce.Areas
  alias MishkaCommerce.Extend.Changes.{Hand, Lost}
  alias MishkaCommerce.Extend.Outward

  @doc "Whether somebody of the store waits for this event."
  @callback waits?(event :: String.t(), site_id :: String.t()) :: boolean()

  @doc "Takes what happened. Anything but `:ok` is asked again."
  @callback happened(t()) :: :ok | :error

  postgres do
    table "mishka_commerce_happenings"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    custom_indexes do
      index [:inserted_at], all_tenants?: true
    end
  end

  oban do
    triggers do
      trigger :hand do
        action :system_hand
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :waiting)
        scheduler_cron "* * * * *"
        queue :commerce_told
        max_attempts 8
        on_error :system_lose
        scheduler_module_name MishkaCommerce.Extend.Happening.HandScheduler
        worker_module_name MishkaCommerce.Extend.Happening.HandWorker
      end

      trigger :prune do
        action :system_prune
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(state == :lost and inserted_at < ago(30, :day))
        scheduler_cron "50 3 * * *"
        queue :commerce_told
        scheduler_module_name MishkaCommerce.Extend.Happening.PruneScheduler
        worker_module_name MishkaCommerce.Extend.Happening.PruneWorker
      end
    end
  end

  actions do
    read :read do
      description "What is still to be told in the store, and what could not be."
      primary? true
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :system_every do
      description "The same of every store, for the job."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    create :system_note do
      description "Notes what happened, and has it told once the transaction is through."
      accept [:event, :record_id, :called, :facts, :by_rule]
      change run_oban_trigger(:hand)
    end

    destroy :system_hand do
      description "Hands it to everybody who waits, and forgets it. It stays while one of them could not take it."
      require_atomic? false
      change Hand
    end

    update :system_lose do
      description "Stops trying."
      require_atomic? false
      accept []
      change set_attribute(:state, :lost)
      change Lost
    end

    destroy :system_prune do
      description "Forgets one that was lost, after 30 days."
      primary? true
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy action([:system_every, :system_note, :system_hand, :system_lose, :system_prune]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :event, :string do
      allow_nil? false
      public? true
      constraints match: ~r/\A(#{Enum.map_join(Outward.all(), "|", &Regex.escape/1)})\z/
    end

    attribute :record_id, :string,
      allow_nil?: false,
      public?: true,
      constraints: [max_length: 60]

    attribute :called, :string, public?: true, constraints: [max_length: 60]
    attribute :facts, :map, allow_nil?: false, public?: true, default: %{}
    attribute :by_rule, :uuid, public?: true

    attribute :state, :atom do
      allow_nil? false
      public? true
      default :waiting
      constraints one_of: [:waiting, :lost]
    end

    create_timestamp :inserted_at, public?: true
  end

  @doc """
  Notes what a notice says to whoever must hear of it for sure, in the transaction of the caller. A notice that says nothing outward
  (`MishkaCommerce.Extend.Outward`), or that nobody of the store waits for, costs no row.
  """
  @spec note(String.t(), map(), String.t()) :: :ok
  def note(notice, payload, site_id) do
    for %{event: event} = told <- Outward.of(notice, payload), waits?(event, site_id) do
      about = Map.put(told, :by_rule, payload[:by_rule])

      __MODULE__
      |> Ash.Changeset.for_create(:system_note, about, tenant: site_id, authorize?: false)
      |> Ash.create!()
    end

    :ok
  end

  defp waits?(event, site_id), do: Enum.any?(Areas.listeners(), & &1.waits?(event, site_id))
end
