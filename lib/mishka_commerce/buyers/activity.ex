# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Activity do
  @moduledoc """
  What the staff did to a store's customers, in the CMS's Activity log: one more branch of the log's query
  (`MishkaCmsCore.Activity.Behaviours.UnionSource`), over `MishkaCommerce.Buyers.CustomerEvent`.

  A buyer's data is in no event log (ADR 0012), so an entry says what was done, when and by whom, and links to
  the customer's page. It never names the customer, and the search looks at the sentences alone. A store's
  admin reads the entries of their own store, and only who may read customers sees any.

  What a buyer did themself, and what the shop did, is on the customer's page and not here.

  An amount is on the customer's page alone.
  """

  use MishkaCmsCore.ProviderRegistry, event: "activity:sources", priority: 50
  use Gettext, backend: MishkaCmsCore.Gettext

  @behaviour MishkaCmsCore.Activity.Behaviours.UnionSource

  alias AshPostgres.DataLayer.Info
  alias MishkaCmsCore.Activity.{Helpers, Query}
  alias MishkaCommerce.Buyers.{Customer, CustomerEvent}
  alias MishkaCommerceWeb.Parts.Buyers.{Lines, List}

  @resource to_string(Customer)
  @prefix "commerce_customer_"
  @warned ~w(blocked tax_stopped credit_given credit_taken merged)a

  @impl MishkaCmsCore.Activity.Behaviours.UnionSource
  def id, do: "commerce_customers"

  @impl MishkaCmsCore.Activity.Behaviours.UnionSource
  def resources, do: [{gettext("Customer"), @resource}]

  @impl MishkaCmsCore.Activity.Behaviours.UnionSource
  def scoped?, do: true

  @impl MishkaCmsCore.Activity.Behaviours.UnionSource
  def sentences, do: Enum.map(CustomerEvent.kinds(), &{@prefix <> to_string(&1), words(&1)})

  @impl MishkaCmsCore.Activity.Behaviours.UnionSource
  def union_branch(%{severity: severity} = read) when severity in [nil, "info", "warn"] do
    resource = "'#{@resource}'"
    action = "('#{@prefix}' || e.kind)"

    sql = """
    (SELECT '#{id()}' AS source, #{resource} AS resource,
            #{action} AS action,
            e.customer_id::text AS source_id,
            e.id::text AS event_id,
            e.site_id::text AS site_id,
            e.actor_id::text AS user_id,
            e.inserted_at AS inserted_at,
            jsonb_build_object('kind', e.kind) AS payload
       FROM (SELECT * FROM #{Info.table(CustomerEvent)}
              WHERE actor_id IS NOT NULL#{Query.version_site_clause(read.site_id, false)}) e
      WHERE TRUE#{severity_clause(severity)}#{Query.resource_clause(resource)}#{Query.shown_clause(resource, read.shown)}#{Query.search_clause([action], action, Map.get(read, :search_actions, []))}#{Query.scope_clause(read, record: "e.customer_id", at: "e.inserted_at")}
      ORDER BY e.inserted_at DESC
      LIMIT $1)\
    """

    {sql, []}
  end

  def union_branch(_read), do: nil

  defp severity_clause(nil), do: ""
  defp severity_clause("warn"), do: " AND e.kind IN (#{warned()})"
  defp severity_clause("info"), do: " AND e.kind NOT IN (#{warned()})"

  defp warned, do: Enum.map_join(@warned, ", ", &"'#{&1}'")

  @impl MishkaCmsCore.Activity.Behaviours.UnionSource
  def entry_from_row(row) do
    kind = Enum.find(CustomerEvent.kinds(), &(to_string(&1) == row["payload"]["kind"]))
    warned? = kind in @warned

    %{
      id: "commerce-customer-" <> to_string(row["event_id"]),
      resource_label: gettext("Customer"),
      action: kind,
      severity: (warned? && :warn) || :info,
      tone: nil,
      badge_label: gettext("CUSTOMER"),
      badge_tone: (warned? && :amber) || :indigo,
      inserted_at: Helpers.to_datetime(row["inserted_at"]),
      source_id: row["source_id"],
      site_id: row["site_id"],
      user_id: row["user_id"],
      link: List.path(row["source_id"]),
      message: words(kind)
    }
  end

  defp words(:credit_given), do: gettext("A customer got store credit by hand")
  defp words(:credit_taken), do: gettext("Store credit of a customer was taken away")
  defp words(:credit_refund), do: gettext("A customer got a refund as store credit")
  defp words(:credit_spent), do: gettext("A customer spent store credit")
  defp words(:credit_expired), do: gettext("Store credit of a customer was not used in time")

  defp words(kind) do
    {words, _icon, _tone} = Lines.event(kind, %{})
    gettext("Customer: {$what}", what: words)
  end
end
