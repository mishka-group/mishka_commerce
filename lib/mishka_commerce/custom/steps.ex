# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Steps do
  @moduledoc """
  What the "then" of a rule can do (`MishkaCommerce.Custom.Rule`), and the doing of it, as the system and in a job.

  | Step | Does | About |
  |---|---|---|
  | `hold` | keeps the order from moving until somebody releases it, with the rule's name as the reason | an order |
  | `tag_buyer` | adds a tag to its buyer | an order |
  | `note` | writes a line into the history of the order | an order |
  | `email` | sends its buyer an email a plugin brought (`MishkaCommerce.Plugin.Email`), when the store has it on | an order |
  | `tell` | one notice in the notification centre, for who keeps those records | both |

  and those of the plugins (`MishkaCommerce.Plugin.RulePart`). Each one may be asked twice for one run, and holds, tags and sends once.

  Everything a step changes carries the run in its context (`context/1`), so what follows from it starts no other rule
  (`MishkaCommerce.Resources.Changes.Tell`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Notify
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Custom.RuleParts
  alias MishkaCommerce.{Failure, Mail, Plugins}
  alias MishkaCommerce.Mail.Kind
  alias MishkaCommerce.Orders.Changes.Happened
  alias MishkaCommerce.Orders.Facts
  alias MishkaCommerce.Plugin.RulePart
  alias MishkaCommerceWeb.Shared.Refusal

  @orders "/admin/dashboard/commerce/orders/"
  @products "/admin/dashboard/commerce/products/"
  @order "admin:dashboard:commerce:order"
  @stock "admin:dashboard:commerce:stock"

  @most_lines 5

  @typedoc "How a step went: done, or there was nothing to do it to."
  @type outcome :: {:ok, :done | :nothing} | {:error, String.t()}

  @doc "The steps of a rule about a `subject`, as the rows of a form take them."
  @spec all(:order | :product, String.t() | nil) :: [map()]
  def all(subject, site_id), do: own(subject, site_id) ++ RuleParts.steps(subject, site_id)

  defp own(:product, _site_id), do: [tell()]

  defp own(:order, site_id) do
    [
      %{
        key: "hold",
        needs: :order_move,
        label: gettext("Hold the order"),
        kind: :none,
        icon: "pause"
      },
      %{
        key: "tag_buyer",
        needs: :customer,
        label: gettext("Add a tag to the buyer"),
        kind: :text,
        icon: "tag"
      },
      %{
        key: "pack_first",
        needs: :order_move,
        label: gettext("Put it first in the list to pack"),
        kind: :none,
        icon: "bolt"
      },
      %{
        key: "slip",
        needs: :order_move,
        label: gettext("Print a line on the packing slip"),
        kind: :text,
        icon: "print"
      },
      %{key: "note", label: gettext("Add a note to the order"), kind: :text, icon: "chat"},
      tell()
      | emails(site_id)
    ]
  end

  defp tell do
    %{
      key: "tell",
      label: gettext("Tell the team in the notification centre"),
      kind: :none,
      icon: "bell"
    }
  end

  defp emails(nil), do: []

  defp emails(site_id) do
    case for(%{plugin: plugin} = kind when plugin != nil <- Kind.all(site_id), do: kind) do
      [] ->
        []

      kinds ->
        [
          %{
            key: "email",
            needs: :customer,
            label: gettext("Email the buyer"),
            kind: :choice,
            choices: Enum.map(kinds, &{&1.label, &1.key}),
            icon: "mail"
          }
        ]
    end
  end

  @doc "What an action a step calls is given, so that what follows from it starts no other rule."
  @spec context(struct()) :: map()
  def context(%{id: id}), do: %{shared: %{commerce_rule: id}}

  @doc "Does one step of `run` to its `record`. `rule` is the name of the rule."
  @spec run(map(), struct(), struct(), String.t()) :: outcome()
  def run(%{"field" => "hold"}, _run, %{state: :on_hold}, _rule), do: {:ok, :nothing}

  def run(%{"field" => "hold"}, run, order, rule),
    do:
      order |> MishkaCommerce.hold_order(gettext("Rule: {$rule}", rule: rule), as(run)) |> told()

  def run(%{"field" => "tag_buyer"}, _run, %{customer_id: nil}, _rule), do: {:ok, :nothing}

  def run(%{"field" => "tag_buyer", "value" => tag}, run, %{customer_id: id}, _rule) do
    case Ash.get(Customer, id, [not_found_error?: false] ++ as(run)) do
      {:ok, %{erased_at: nil} = customer} ->
        customer |> MishkaCommerce.tag_customer(tag, as(run)) |> told()

      {:ok, _gone} ->
        {:ok, :nothing}

      {:error, error} ->
        told({:error, error})
    end
  end

  def run(%{"field" => "pack_first"}, _run, %{pack_first: true}, _rule), do: {:ok, :nothing}

  def run(%{"field" => "pack_first"}, run, order, _rule),
    do: to_pack(order, %{pack_first: true}, run)

  def run(%{"field" => "slip", "value" => line}, run, %{slip_lines: lines} = order, _rule) do
    if line in lines or length(lines) >= @most_lines,
      do: {:ok, :nothing},
      else: to_pack(order, %{slip_lines: lines ++ [line]}, run)
  end

  def run(%{"field" => "note", "value" => words}, _run, order, _rule),
    do: order |> Happened.write(:note, %{by: :system, words: words}) |> told()

  def run(%{"field" => "email", "value" => email}, run, order, _rule) do
    case Mail.post(order.site_id, email, %{once: run.id, order_id: order.id}) do
      {:ok, :off} -> {:error, gettext("This email is switched off on the page Emails.")}
      {:ok, _letter} -> {:ok, :done}
      {:error, :unknown_email} -> {:error, gettext("This email is not there any more.")}
      {:error, error} -> told({:error, error})
    end
  end

  def run(%{"field" => "tell"}, run, record, rule) do
    %{
      type: "commerce:rule:told",
      title: rule,
      body: called(record, run),
      severity: :info,
      link: link(run),
      source: "mishka_commerce"
    }
    |> Notify.deliver([site_id: run.site_id] ++ whom(run))
    |> told()
  end

  def run(%{"field" => key} = step, run, record, rule) do
    with {:ok, plugin} <- Plugins.fetch(RulePart, key, run.site_id),
         {:ok, answer} <-
           Failure.guarded(plugin, :run, [step["value"], about(run, record, rule), run.site_id]) do
      answered(answer)
    else
      :error ->
        {:error, gettext("The plugin of this step is off, or it stopped with an error.")}
    end
  end

  defp to_pack(order, facts, run),
    do: order |> Ash.update(facts, [action: :system_to_pack] ++ as(run)) |> told()

  defp answered(:ok), do: {:ok, :done}

  defp answered({:error, sentence}) when is_binary(sentence),
    do: {:error, String.slice(sentence, 0, 300)}

  defp answered(_another), do: {:error, gettext("The plugin of this step gave a wrong answer.")}

  defp about(%{subject: subject} = run, record, rule) do
    given = %{run_id: run.id, rule: rule, event: run.event, context: context(run)}

    case subject do
      :order -> Map.put(given, :order, Facts.of(record))
      :product -> Map.merge(given, %{product: record, variant_id: run.variant_id})
    end
  end

  defp as(run), do: [tenant: run.site_id, authorize?: false, context: context(run)]

  defp told({:error, error}), do: {:error, Refusal.sentence(error)}
  defp told(_done), do: {:ok, :done}

  @doc "What a person calls the record of a run: the number of the order, the name of the product and its variant."
  @spec called(struct(), map()) :: String.t()
  def called(record, %{subject: :order}), do: record.number

  def called(record, %{variant_id: variant_id, site_id: site_id}) do
    main = %{language: Languages.primary(site_id)}

    %{name_in: name, variants: variants} =
      Ash.load!(record, [name_in: main, variants: [options_label: main]],
        tenant: site_id,
        authorize?: false
      )

    case Enum.find(variants, &(&1.id == variant_id)) do
      %{options_label: "" <> label} when label != "" ->
        gettext("{$product}, {$variant}", product: name, variant: label)

      _whole_or_only_one ->
        name
    end
  end

  @doc "Where the record of a run opens."
  @spec link(map()) :: String.t()
  def link(%{subject: :order, record_id: id}), do: @orders <> id
  def link(%{record_id: id}), do: @products <> id

  defp whom(%{subject: :order}), do: [tenant_permissions: @order, master_permissions: @order]
  defp whom(_product), do: [tenant_permissions: @stock, master_permissions: @stock]
end
