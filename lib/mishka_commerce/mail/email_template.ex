# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.EmailTemplate do
  @moduledoc """
  What a store changed of one of its emails: whether it goes, its words in each language, and the discount code that stands in it.
  An email with no row is as Commerce ships it (`MishkaCommerce.Mail.Kind`), and so is a language with no words here, so a new
  text of Commerce reaches every store that wrote none.

  `texts` is one nested shape, a language each. `:write` puts one language in and leaves the others; `:reset` takes one out again.
  Two people who write two languages at once both keep theirs, as the row is locked while its texts are put together
  (`MishkaCommerce.Mail.Templates`).

  No text has anything of a buyer in it, so every change is in the store's history.
  """

  use Ash.Resource,
    otp_app: :mishka_commerce,
    domain: MishkaCommerce,
    data_layer: AshPostgres.DataLayer,
    notifiers: [Ash.Notifier.PubSub],
    extensions: [AshEvents.Events, GuardedStruct.AshResource],
    fragments: [MishkaCommerce.Resources.Fragments.StorefrontPolicies]

  use Gettext, backend: MishkaCmsCore.Gettext

  @behaviour MishkaCommerce.Store.Told

  alias MishkaCmsCore.Runtime.Resources.Validations.TenantContext
  alias MishkaCommerce.Mail.Kind

  @heading 70
  @text 400

  postgres do
    table "mishka_commerce_email_templates"
    repo Application.compile_env!(:mishka_cms_core, :repo)

    references do
      reference :site, on_delete: :delete
    end
  end

  events do
    event_log MishkaCommerce.EventLog
    only_actions [:switch, :write, :reset]
  end

  guardedstruct do
    auto_wire true

    sub_field :texts, {:array, :map}, structs: true, authorized_fields: true do
      field :language, :string, enforce: true, derives: "validate(string, not_empty, max_len=35)"

      field :heading, :string,
        enforce: true,
        derives: "sanitize(trim, squish) validate(string, not_empty, max_len=#{@heading})"

      field :text, :string,
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=#{@text})"
    end
  end

  actions do
    read :read do
      description "What the store changed of its emails."
      primary? true
    end

    create :open do
      description "The row of an email, made when there is none, and locked until the transaction ends."
      primary? true
      accept [:email]
      upsert? true
      upsert_identity :one_an_email
      upsert_fields [:updated_at]
      validate {TenantContext, require_master: false}
    end

    update :switch do
      description "Sends the email, or no longer does."
      require_atomic? false
      accept [:on]
      validate {TenantContext, require_master: false}
    end

    update :write do
      description "Writes the words of one or more languages, and the code that stands in it."
      primary? true
      require_atomic? false
      accept [:texts, :code]
      validate {TenantContext, require_master: false}
    end

    update :reset do
      description "Goes back to the words Commerce ships, in the languages that are no longer in `texts`."
      require_atomic? false
      accept [:texts]
      validate {TenantContext, require_master: false}
    end
  end

  pub_sub do
    module MishkaCommerce.Topics
    prefix "commerce"
    publish_all :create, ["area", "emails", "changed"]
    publish_all :update, ["area", "emails", "changed"]
  end

  attributes do
    uuid_v7_primary_key :id

    attribute :email, :string do
      allow_nil? false
      public? true
      constraints max_length: 80
      description "Which email: the key of a `MishkaCommerce.Mail.Kind`."
    end

    attribute :on, :boolean do
      public? true

      description "Whether it goes. Nothing while nobody touched the switch: as Commerce ships it."
    end

    attribute :code, :string do
      public? true
      constraints max_length: 60
      description "The discount code that stands in it, for an email that takes one."
    end

    attribute :texts, {:array, :map} do
      allow_nil? false
      default []
      public? true
      constraints max_length: 60
      description "`language`, `heading` and `text` in each language somebody wrote."
    end

    create_timestamp :inserted_at, public?: true
    update_timestamp :updated_at, public?: true
  end

  calculations do
    calculate :name, :string, expr(email) do
      public? true
      description "What the store's history names it by."
    end
  end

  identities do
    identity :one_an_email, [:email]
  end

  @doc "The most characters of a heading."
  @spec heading_length() :: pos_integer()
  def heading_length, do: @heading

  @doc "The most characters of a text."
  @spec text_length() :: pos_integer()
  def text_length, do: @text

  @impl MishkaCommerce.Store.Told
  def told(:switch, %{"on" => on?}, key) when on? in [false, "false"],
    do: gettext("The email {$email} was switched off", email: named(key))

  def told(:switch, _data, key),
    do: gettext("The email {$email} was switched on", email: named(key))

  def told(:write, _data, key),
    do: gettext("The text of the email {$email} was changed", email: named(key))

  def told(:reset, _data, key),
    do: gettext("The email {$email} went back to the text of Commerce", email: named(key))

  @impl MishkaCommerce.Store.Told
  def told_in, do: gettext("Emails")

  defp named(nil), do: gettext("of the shop")

  defp named(key) do
    case Enum.find(Kind.own(), &(&1.key == key)) do
      nil -> key
      kind -> Gettext.dgettext(MishkaCmsCore.Gettext, "default", kind.label)
    end
  end
end
