# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Webhook do
  @moduledoc """
  An address a store tells what happens: another system hears of an order the moment it is placed. Each call is a
  `MishkaCommerce.Extend.WebhookDelivery`.

  ## The address

  `https` only, up to 200 letters, once per store, and never into the network of the server: it is asked where it leads as it is
  saved (`MishkaCommerce.Extend.Changes.OpenAddress`) and again before each call. It may hold a token of the other system in its
  path, so it is `sensitive?` and is called `secret_url`: no log and no row of the history has it, and the box of a form that is
  typed in is left out of the server's log by its name.

  The name is asked before the transaction, so that no lock waits for a name server. That is all a person of another store
  could bring about, so `:create` may do it before the fence of its policy answers.

  ## The secret

  Each call is signed with it (`MishkaCommerce.Extend.Sending`). It is made here, is in the metadata `:plaintext_secret` of the
  answer of `:create` once, and is kept sealed (`MishkaCommerce.Helpers.Secret`), since every call needs it again.
  `:renew_secret` makes another. For a day after that a call is signed with both, so the other system can change it without losing one.

  ## How many

  A store has as many as its setting `commerce.extend.webhooks` says, 10 until somebody changes it, and tests one ten times a
  minute at most (`MishkaCommerce.Extend.Changes.Pace`): the jobs that call are shared by all stores.

  ## Turned off by itself

  When 20 calls in a row were lost (`MishkaCommerce.Extend.Changes.Reckon`), each after its five tries, nobody is listening there. It
  is turned off then, `off_why` says so, and the people who may keep webhooks are told. One call that arrives begins the count again, and so does a person who turns it on.

  ## Off, and removed

  One that is off is sent nothing, and what happened meanwhile is not sent later: `:switch` ends what still waited.
  `:remove` keeps the row, without its secret, for the deliveries that name it, and frees its address.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    primary_read_warning?: false,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.DeveloperPolicies,
      MishkaCommerce.Extend.Fragments.WebhookScreen
    ]

  use Gettext, backend: MishkaCmsCore.Gettext

  @behaviour MishkaCommerce.Store.Told

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Extend.Changes.{EndWaiting, MakeSecret, OpenAddress, Reckon}
  alias MishkaCommerce.Extend.{Outward, WebhookDelivery}
  alias MishkaCommerce.Extend.Validations.Room

  @needed dgettext_noop("errors", "is required")
  @pick dgettext_noop("errors", "Pick at least one event.")
  @here dgettext_noop("errors", "This address is on the list already.")
  @month 30

  postgres do
    table "mishka_commerce_webhooks"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end

    identity_wheres_to_sql one_address: "removed_at IS NULL"
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:create, :update, :switch, :renew_secret, :remove, :system_turn_off]
  end

  guardedstruct do
    auto_wire true
    field :secret_url, :string, derives: "sanitize(trim)"
  end

  actions do
    read :read do
      description "The webhooks of the store, the newest first, without the removed ones."
      primary? true
      filter expr(is_nil(removed_at))
      prepare build(sort: [inserted_at: :desc, id: :desc])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    read :every do
      description "The webhooks of the store with the removed ones, for the deliveries that name them."
    end

    read :system_listening do
      description "The webhooks that are told this event."
      argument :event, :string, allow_nil?: false
      filter expr(is_nil(removed_at) and on and ^arg(:event) in events)
    end

    create :create do
      description "Adds an address. Its signing secret is in the metadata `:plaintext_secret` of the answer, this once."
      primary? true
      accept [:secret_url, :events]
      allow_post_action_authorization? true
      validate {TenantContext, require_master: false}
      validate present(:secret_url), message: @needed
      validate attribute_does_not_equal(:events, []), message: @pick
      validate Room
      change OpenAddress
      change MakeSecret
    end

    update :update do
      description "Changes which events it is told."
      primary? true
      accept [:events]
      validate attribute_does_not_equal(:events, []), message: @pick
    end

    update :switch do
      description "Turns it on or off. Off ends what still waited to be sent."
      require_atomic? false
      accept [:on]
      change set_attribute(:off_why, nil)
      change set_attribute(:lost_in_a_row, 0)
      change EndWaiting
    end

    update :renew_secret do
      description "Makes another signing secret, in the metadata `:plaintext_secret` this once. The one before is good for a day more."
      require_atomic? false
      accept []

      validate attribute_equals(:removed_at, nil),
        message: dgettext_noop("errors", "This webhook was removed.")

      change MakeSecret
    end

    update :system_arrived do
      description "Notes that a call arrived."
      accept []
      change set_attribute(:lost_in_a_row, 0)
    end

    update :system_lost do
      description "Notes that a call was given up, and turns it off when that were too many in a row."
      require_atomic? false
      accept []
      change atomic_update(:lost_in_a_row, expr(lost_in_a_row + 1))
      change Reckon
    end

    update :system_turn_off do
      description "Turns off one that does not answer."
      require_atomic? false
      accept []
      change set_attribute(:on, false)
      change set_attribute(:off_why, :no_answer)
      change EndWaiting
    end

    update :remove do
      description "Takes it off the list. What was sent to it stays in the deliveries."
      require_atomic? false
      accept []
      change set_attribute(:removed_at, &DateTime.utc_now/0)
      change set_attribute(:on, false)
      change set_attribute(:secret, nil)
      change set_attribute(:old_secret, nil)
      change EndWaiting
    end
  end

  policies do
    policy action([:system_listening, :system_arrived, :system_lost, :system_turn_off]) do
      forbid_if always()
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"

    publish_all :create, ["webhook", [nil, :site_id], "created"]
    publish_all :create, ["area", "deliveries", "changed"]
    publish_all :update, ["webhook", [nil, :site_id], "updated"]
    publish_all :update, ["area", "deliveries", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :secret_url, :string do
      allow_nil? false
      public? true
      sensitive? true
      constraints max_length: 200
    end

    attribute :events, {:array, :string} do
      allow_nil? false
      public? true
      default []
      constraints items: [match: ~r/\A(#{Enum.map_join(Outward.told(), "|", &Regex.escape/1)})\z/]
    end

    attribute :secret, :string, sensitive?: true
    attribute :old_secret, :string, sensitive?: true
    attribute :old_secret_until, :utc_datetime_usec

    attribute :lost_in_a_row, :integer do
      allow_nil? false
      public? true
      default 0
      description "How many calls were given up since one arrived."
    end

    attribute :off_why, :atom do
      public? true
      constraints one_of: [:no_answer]
      description "Why it is off, when no person turned it off."
    end

    attribute :on, :boolean, allow_nil?: false, public?: true, default: true
    attribute :removed_at, :utc_datetime_usec, public?: true

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at
  end

  relationships do
    has_many :deliveries, WebhookDelivery
  end

  aggregates do
    count :sent, :deliveries do
      public? true
      description "How many calls arrived in 30 days, without the tests."
      filter expr(state == :sent and not test and inserted_at > ago(@month, :day))
    end

    count :lost, :deliveries do
      public? true
      description "How many calls were given up in 30 days, without the tests."

      filter expr(
               state == :lost and failure != :off and not test and inserted_at > ago(@month, :day)
             )
    end

    avg :took, :deliveries, :took_ms do
      public? true
      filter expr(state == :sent and inserted_at > ago(@month, :day))
    end

    first :last_state, :deliveries, :state do
      public? true
      sort inserted_at: :desc
    end

    max :last_at, :deliveries, :inserted_at, public?: true
  end

  identities do
    identity :one_address, [:site_id, :secret_url] do
      where expr(is_nil(removed_at))
      message @here
    end
  end

  @impl MishkaCommerce.Store.Told
  def told(:create, _data, _name), do: gettext("A webhook was added")
  def told(:update, _data, _name), do: gettext("The events of a webhook were changed")
  def told(:switch, %{"on" => true}, _name), do: gettext("A webhook was turned on")
  def told(:switch, _data, _name), do: gettext("A webhook was turned off")
  def told(:remove, _data, _name), do: gettext("A webhook was removed")
  def told(:renew_secret, _data, _name), do: gettext("A webhook was given a new secret")

  def told(:system_turn_off, _data, _name),
    do: gettext("A webhook that did not answer was turned off")

  def told(_other, _data, _name), do: nil

  @impl MishkaCommerce.Store.Told
  def told_in, do: gettext("Developers")
end
