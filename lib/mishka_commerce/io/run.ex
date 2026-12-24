# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Run do
  @moduledoc """
  One export or one import of a list, from the moment a person asks for it: what they asked, how far it is, what became of each row,
  and the file (`MishkaCommerce.Io.FilePart`), until its days are over (ADR 0110).

      {:ok, run} = MishkaCommerce.start_run(%{task: :export, list: "products", format: "csv", columns: ["name", "price"]}, opts)

  ## Its states

  `waiting` for the job, `running`, then `done`. A person can stop it (`stopped`), and one that cannot go on is `failed` with the
  reason in `why`. Both go on from the row they were at (`:go_on`). An import that is a **try** writes nothing; once it is done,
  `:for_real` brings the same file in.

  ## No row twice

  The job works a record at a time, and writes what became of it and the `place` in the file **in the transaction of the record itself**
  (`MishkaCommerce.Io.Running`). So a server that stops in the middle leaves either both or neither, and whoever takes the run up
  goes on behind it. `claim` says which job has the run. A job that was given up for dead and still lives finds another claim there and
  writes nothing. `beat_at` is its last sign of life; a run without one for two minutes is taken up again.

  ## Who sees it

  The person who asked, while they may open the list, and nobody else, not even another admin of the store: the file has what they may
  read (`MishkaCommerce.Io.Checks.OwnRun`). It is read and written as that person, whose permissions are asked anew as the job starts.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshStateMachine, AshOban, MishkaGervaz.Resource],
    fragments: [MishkaCommerce.Io.Fragments.RunTable]

  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  alias AshOban.Checks.AshObanInteraction
  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Io.Changes.{Asked, Forget, Give, Work}
  alias MishkaCommerce.Io.Checks.OwnRun
  alias MishkaCommerce.Resources.Checks.{AdminAction, Master}

  @wanted [:task, :list, :format, :columns, :filters, :ids] ++
            [:source, :link, :existing, :find_by, :as_drafts, :try, :file_name]
  @counts [:rows, :read, :added, :updated, :same, :left, :wrong]

  @doc "The counts a run keeps."
  @spec counts() :: [atom()]
  def counts, do: @counts

  postgres do
    table "mishka_commerce_io_runs"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
      reference :asked_by, on_delete: :delete
    end

    custom_indexes do
      index [:asked_by_id, :inserted_at]
      index [:state], all_tenants?: true
    end
  end

  state_machine do
    state_attribute :state
    initial_states [:waiting]
    default_initial_state :waiting

    transitions do
      transition :stop, from: [:waiting, :running], to: :stopped
      transition :go_on, from: [:stopped, :failed], to: :waiting
      transition :for_real, from: :done, to: :waiting
      transition :system_take, from: [:waiting, :running], to: :running
      transition :system_finish, from: :running, to: :done
      transition :system_fail, from: [:waiting, :running], to: :failed
    end
  end

  oban do
    triggers do
      trigger :work do
        action :system_work
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false

        where expr(
                state == :waiting or
                  (state == :running and (is_nil(beat_at) or beat_at < ago(2, :minute)))
              )

        scheduler_cron "* * * * *"
        queue :commerce_io
        max_attempts 5
        worker_opts unique: [period: :infinity, states: [:available, :scheduled, :retryable]]
        on_error :system_give_up
        scheduler_module_name MishkaCommerce.Io.Run.WorkScheduler
        worker_module_name MishkaCommerce.Io.Run.WorkWorker
      end

      trigger :prune do
        action :system_forget
        read_action :system_every
        use_tenant_from_record? true
        lock_for_update? false
        where expr(not is_nil(keep_until) and keep_until < now())
        scheduler_cron "20 * * * *"
        queue :commerce_io
        scheduler_module_name MishkaCommerce.Io.Run.PruneScheduler
        worker_module_name MishkaCommerce.Io.Run.PruneWorker
      end
    end
  end

  actions do
    read :read do
      description "The runs the person asked for in the store, the newest first."
      primary? true
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :master_read do
      description "The runs a master asked for in any store."
      multitenancy :bypass_all
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
      validate {TenantContext, require_master: true}
    end

    read :system_every do
      description "The runs of every store, for the job."
      multitenancy :bypass_all
      pagination keyset?: true, required?: false
    end

    read :system_lock do
      description "The run as it is now, held until the transaction ends."
      get_by :id
      prepare build(lock: :for_update)
    end

    create :start do
      description "Asks for an export or an import. A job does it, and the person is told when it ends."
      primary? true
      accept @wanted
      argument :path, :string, sensitive?: true
      validate {TenantContext, require_master: false}
      change relate_actor(:asked_by)
      change Asked
      change run_oban_trigger(:work)
    end

    update :stop do
      description "Stops it. What was brought in stays."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change transition_state(:stopped)
      change set_attribute(:claim, nil)
    end

    update :go_on do
      description "Takes it up where it stopped."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}
      change transition_state(:waiting)
      change set_attribute(:why, nil)
      change set_attribute(:claim, nil)
      change run_oban_trigger(:work)
    end

    update :for_real do
      description "Brings the file in that was tried."
      require_atomic? false
      accept []
      validate {TenantContext, require_master: false}

      validate attribute_equals(:try, true),
        message: dgettext_noop("errors", "is in already: only a try can be done for real")

      change transition_state(:waiting)
      change {Forget, only: :results}
      change set_attribute(:try, false)
      change run_oban_trigger(:work)
    end

    update :system_work do
      description "Does it, from where it is."
      require_atomic? false
      transaction? false
      accept []
      change Work
    end

    update :system_take do
      description "Gives it to one job."
      require_atomic? false
      accept [:claim]
      change transition_state(:running)
      change set_attribute(:beat_at, &DateTime.utc_now/0)
      change set_new_attribute(:started_at, &DateTime.utc_now/0)
    end

    update :system_note do
      description "Notes how far it is."
      require_atomic? false

      accept [
        :place,
        :step,
        :later,
        :fetched,
        :bytes,
        :parts,
        :file_name,
        :source_format | @counts
      ]

      change set_attribute(:beat_at, &DateTime.utc_now/0)
    end

    update :system_let_go do
      description "Lets another job have it at once."
      require_atomic? false
      accept []
      change set_attribute(:beat_at, nil)
    end

    update :system_finish do
      description "Ends it."
      require_atomic? false
      accept []
      change transition_state(:done)
      change set_attribute(:claim, nil)
      change set_attribute(:ended_at, &DateTime.utc_now/0)
    end

    update :system_fail do
      description "Ends it with the reason."
      require_atomic? false
      accept [:why]
      change transition_state(:failed)
      change set_attribute(:claim, nil)
      change set_attribute(:ended_at, &DateTime.utc_now/0)
    end

    update :system_give_up do
      description "Ends it once the job failed for good."
      require_atomic? false
      accept []
      change Give
    end

    destroy :system_forget do
      description "Deletes it with its file and its problems, once its days are over."
      primary? true
      require_atomic? false
    end
  end

  policies do
    bypass AshObanInteraction do
      authorize_if always()
    end

    policy AdminAction do
      authorize_if Master
      authorize_if expr(site_id == ^actor(:site_id))
    end

    policy AdminAction do
      forbid_unless OwnRun
      authorize_if always()
    end

    policy action([
             :system_every,
             :system_lock,
             :system_work,
             :system_take,
             :system_note,
             :system_let_go,
             :system_finish,
             :system_fail,
             :system_give_up,
             :system_forget
           ]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["area", "io", "created"]
    publish_all :update, ["area", "io", "changed"]
    publish_all :destroy, ["area", "io", "deleted"]
  end

  multitenancy do
    strategy :attribute
    attribute :site_id
    global? false
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :task, :atom do
      allow_nil? false
      public? true
      constraints one_of: [:export, :import]
    end

    attribute :list, :string do
      allow_nil? false
      public? true
      constraints max_length: 40
      description "The list it is about (`MishkaCommerce.Io.Lists`)."
    end

    attribute :state, :atom do
      allow_nil? false
      default :waiting
      public? true
      constraints one_of: [:waiting, :running, :done, :failed, :stopped]
    end

    attribute :format, :string, allow_nil?: false, default: "csv", public?: true

    attribute :columns, {:array, :string} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 500
      description "Those of an export, in the order of the list. None for every one."
    end

    attribute :filters, :map do
      allow_nil? false
      default %{}
      public? true
      description "What the filters of the page were, for an export of what they show."
    end

    attribute :ids, {:array, :uuid} do
      public? true
      constraints max_length: 1_000
      description "The ticked rows, for an export of those."
    end

    attribute :source, :string do
      allow_nil? false
      default "file"
      public? true
      constraints max_length: 80
      description "Where an import comes from: `file`, `link`, or the key of a plugin."
    end

    attribute :link, :string do
      sensitive? true
      constraints max_length: 2_000

      description "The address of the file. It may open the file to anybody, so it is forgotten once the file is here."
    end

    attribute :existing, :atom do
      allow_nil? false
      default :both
      public? true
      constraints one_of: [:both, :add, :update]
    end

    attribute :find_by, :string, allow_nil?: false, default: "id", public?: true
    attribute :as_drafts, :boolean, allow_nil?: false, default: true, public?: true

    attribute :try, :boolean do
      allow_nil? false
      default false
      public? true
      description "Whether it only says what would change."
    end

    attribute :file_name, :string, public?: true, constraints: [max_length: 200]
    attribute :source_format, :string, constraints: [max_length: 80]
    attribute :fetched, :boolean, allow_nil?: false, default: false
    attribute :bytes, :integer, allow_nil?: false, default: 0, public?: true
    attribute :parts, :integer, allow_nil?: false, default: 0

    attribute :step, :atom do
      allow_nil? false
      default :first
      constraints one_of: [:first, :again]
      description "`again` once every row was read and those that named a later one are written."
    end

    attribute :place, :string do
      description "The last record that is through: its number in the file, or its id in an export."
    end

    attribute :later, {:array, :integer} do
      allow_nil? false
      default []
      description "The numbers of the records that name a later one."
    end

    for count <- @counts do
      attribute count, :integer, allow_nil?: false, default: 0, public?: true
    end

    attribute :why, :string do
      public? true
      sensitive? true
      constraints max_length: 1_000
      description "Why it could not go on, in a sentence."
    end

    attribute :claim, :uuid
    attribute :beat_at, :utc_datetime_usec
    attribute :started_at, :utc_datetime_usec, public?: true
    attribute :ended_at, :utc_datetime_usec, public?: true
    attribute :keep_until, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  relationships do
    belongs_to :site, MishkaCmsCore.Runtime.Site do
      domain MishkaCmsCore.Runtime
      allow_nil? false
      attribute_public? true
    end

    belongs_to :asked_by, User do
      domain MishkaCmsCore.Accounts
      allow_nil? false
      attribute_public? true
    end

    has_many :problems, MishkaCommerce.Io.Problem
    has_many :file_parts, MishkaCommerce.Io.FilePart
  end

  calculations do
    calculate :has_file, :boolean, expr(task == :export and state == :done and parts > 0) do
      public? true
      description "Whether there is a file to download."
    end
  end

  identities do
    identity :one_per_store, [:id]
  end
end
