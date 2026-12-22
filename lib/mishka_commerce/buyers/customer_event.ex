# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.CustomerEvent do
  @moduledoc """
  One thing that happened to a customer, for "What happened" on their page: which, when, and who did it.

  A buyer's data is not in the event log (ADR 0012), so this is the only history of it. `kind` says what
  happened, and `facts` holds no more than what the thing was about: the amount and the currency, the kind of
  consent, where an answer or a credit came from, the names of the fields that changed, and the tag. A tag is the
  store's own word to group people by, and the only text here that somebody typed: an erase takes it out of these
  rows too. What was typed in a field, before or after, is never here. The words are the page's, in its reader's language
  (`MishkaCommerceWeb.Parts.Buyers.Lines`).

  Rows are only ever added, by the action that did the thing and in its transaction
  (`MishkaCommerce.Buyers.Changes.Happened`). A merge moves them to the one who stays.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    extensions: [GuardedStruct.AshResource],
    fragments: [
      MishkaCommerce.Resources.Fragments.CustomerPolicies,
      MishkaCommerce.Buyers.Fragments.OfCustomer,
      MishkaCommerce.Buyers.Fragments.HistoryList
    ]

  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Resources.Calculations.DoneBy

  @kinds [
    :added,
    :claimed,
    :changed,
    :tagged,
    :untagged,
    :noted,
    :blocked,
    :unblocked,
    :tax_number,
    :tax_stopped,
    :tax_charged,
    :credit_given,
    :credit_taken,
    :credit_refund,
    :credit_spent,
    :credit_expired,
    :agreed,
    :withdrew,
    :address,
    :merged
  ]

  postgres do
    table "mishka_commerce_customer_events"

    references do
      reference :actor, on_delete: :nilify
    end

    custom_indexes do
      index [:customer_id, :inserted_at]
    end
  end

  guardedstruct do
    auto_wire true

    sub_field :facts, :map do
      authorized_fields true
      field :amount_minor, :integer, derives: "validate(optional=[integer])"
      field :currency, :string, derives: "validate(optional=[string, max_len=3])"
      field :consent, :string, derives: "validate(optional=[string, max_len=20])"
      field :source, :string, derives: "validate(optional=[string, max_len=40])"
      field :fields, {:array, :string}, derives: "validate(optional=[list])"
      field :tag, :string, derives: "validate(optional=[string, max_len=200])"

      field :did, :string,
        derives: "validate(optional=[enum=String[added::changed::removed::main]])"

      field :by, :string, derives: "validate(optional=[enum=String[system]])"
    end
  end

  actions do
    read :of_customer do
      description "What happened to one customer, the newest first."
      argument :customer_id, :uuid, allow_nil?: false
      filter expr(customer_id == ^arg(:customer_id))
      prepare build(sort: [inserted_at: :desc, id: :desc], load: [:done_by])
      pagination offset?: true, keyset?: true, required?: false, countable: true
    end

    create :system_write do
      description "Writes down what an action just did."
      accept [:customer_id, :kind, :facts, :actor_id]
    end

    update :system_move do
      description "Hands the row to the customer who stays."
      accept [:customer_id]
    end
  end

  attributes do
    attribute :kind, :atom do
      allow_nil? false
      public? true
      constraints one_of: @kinds
    end

    attribute :facts, :map do
      allow_nil? false
      default %{}
      public? true

      description "The fields of `facts` in the `guardedstruct`, read back with text keys, nil where the kind has none."
    end
  end

  policies do
    policy action([:system_write, :system_move]) do
      forbid_if always()
    end
  end

  relationships do
    belongs_to :actor, User do
      domain MishkaCmsCore.Accounts
      attribute_public? true
      description "Who did it. Nobody for a buyer's own act and for the system's."
    end
  end

  signals_in do
    from MishkaCommerce.Buyers.Signals do
      on :customer_merged, :system_move,
        read_action: :system_of_customer,
        args: [customer_id: :from_id],
        inputs: [customer_id: :to_id]
    end
  end

  calculations do
    calculate :done_by, :term, {DoneBy, of: :actor_id} do
      description "Who of the staff did it, as far as the reader may know. Nobody for a buyer's own act and the system's."
    end
  end

  @doc "Every kind."
  @spec kinds() :: [atom()]
  def kinds, do: @kinds
end
