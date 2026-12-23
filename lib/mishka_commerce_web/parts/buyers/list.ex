# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Buyers.List do
  @moduledoc """
  What the list of customers draws and asks (`MishkaCommerce.Buyers.Fragments.CustomerList`): its cells, its
  filters and what its bar of picked rows hands the page.

  The page hears `{:buyers_picked, :tag | :merge, customers}`, the picked rows read again as the reader.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCoreWeb.Live.Admin.Picked
  alias MishkaCommerce.{Amount, Failure}
  alias MishkaCommerce.Buyers.Helpers
  alias MishkaCommerceWeb.Components
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.FieldTypes.Money, as: MoneyField
  alias MishkaCommerceWeb.Parts.Buyers.Lines
  alias MishkaGervaz.Table.Templates.Shared

  @doc "The page of one customer."
  @spec path(map() | String.t()) :: String.t()
  def path(%{id: id}), do: path(id)
  def path(id) when is_binary(id), do: "/admin/dashboard/commerce/customers/" <> id

  ## Cells

  @doc "The line under a name."
  @spec email(map()) :: String.t() | nil
  def email(%{is_erased: true}), do: gettext("Name, email and addresses are removed")
  def email(%{email: email}), do: Helpers.readable(email)

  @doc "Whether the row is of somebody who does not buy any more."
  @spec faded?(map()) :: boolean()
  def faded?(%{is_erased: erased, blocked: blocked}), do: erased == true or blocked == true

  @doc "Where they live, of their default address."
  @spec place(map()) :: Phoenix.LiveView.Rendered.t()
  def place(record) do
    assigns = %{__changed__: nil, place: where(record)}

    ~H"""
    <span class="block truncate text-xs font-semibold text-[#5c5a54]"><bdi>{@place}</bdi></span>
    """
  end

  defp where(%{is_erased: true}), do: gettext("Removed")
  defp where(record), do: Lines.place(record)

  @doc "The store credit they have, or nothing."
  @spec credit(map()) :: Phoenix.LiveView.Rendered.t()
  def credit(record) do
    assigns = %{__changed__: nil, credit: money(record)}

    ~H"""
    <span
      :if={@credit}
      title={gettext("A balance they can spend at the checkout")}
      class={["text-[13px] font-semibold text-[#177a53]", Components.space_font()]}
    >
      {@credit}
    </span>
    """
  end

  defp money(%{credit: %Money{} = credit}),
    do: if(Money.positive?(credit), do: Amount.words(credit))

  defp money(_none), do: nil

  @doc "The first tag, and how many more."
  @spec tags(map()) :: Phoenix.LiveView.Rendered.t()
  def tags(%{tags: tags}) do
    {shown, more} = Enum.split(tags, 1)
    assigns = %{__changed__: nil, shown: shown, more: more}

    ~H"""
    <span class="flex min-w-0 items-center gap-1.5 overflow-hidden">
      <Components.chip :for={tag <- @shown}>{tag}</Components.chip>
      <span
        :if={@more != []}
        title={Localized.list(@more)}
        class="text-[11px] font-bold text-[#6f6d68]"
      >
        +{length(@more)}
      </span>
    </span>
    """
  end

  @doc "Whether they take news by email."
  @spec mail(map()) :: Phoenix.LiveView.Rendered.t()
  def mail(%{takes_emails: takes}) do
    assigns = %{
      __changed__: nil,
      takes?: takes == true,
      words: (takes && gettext("Takes emails")) || gettext("No emails")
    }

    ~H"""
    <span title={@words} class={["inline-flex", (@takes? && "text-[#177a53]") || "text-[#c4c1b8]"]}>
      <Components.glyph name="mail" size={14} />
      <span class="sr-only">{@words}</span>
    </span>
    """
  end

  ## Filters

  @doc "The choices of the Emails filter."
  @spec mail_options() :: [{String.t(), String.t()}]
  def mail_options, do: [{gettext("Takes emails"), "yes"}, {gettext("No emails"), "no"}]

  @doc "Those who take emails, or those who do not."
  @spec by_mail(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_mail(query, "yes", _state), do: Ash.Query.filter(query, takes_emails)
  def by_mail(query, "no", _state), do: Ash.Query.filter(query, not takes_emails)
  def by_mail(query, _any, _state), do: query

  @doc "The choices of the Store credit filter."
  @spec credit_options() :: [{String.t(), String.t()}]
  def credit_options, do: [{gettext("With store credit"), "yes"}, {gettext("Without"), "no"}]

  @doc "Those who have store credit, or those who have none."
  @spec by_credit(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def by_credit(query, "yes", _state), do: Ash.Query.filter(query, has_credit)

  def by_credit(query, "no", _state),
    do: Ash.Query.filter(query, is_nil(credit_worth) or not has_credit)

  def by_credit(query, _any, _state), do: query

  @doc "How many the list holds with the filters as they are, beside the filters."
  @spec found(non_neg_integer()) :: String.t()
  def found(count) do
    gettext(
      """
      .input {$count :number}
      .match $count
      one {{{$count} customer}}
      *   {{{$count} customers}}\
      """,
      count: count
    )
  end

  @doc "The orders the list can be put in, beside its own: the newest buyer first."
  @spec order_options(map()) :: [{String.t(), String.t()}]
  def order_options(%{current_user: %{site_id: nil}}) do
    [
      {gettext("Name, A to Z"), "name"},
      {gettext("Most store credit first, by currency"), "credit"}
    ]
  end

  def order_options(_state) do
    [
      {gettext("Name, A to Z"), "name"},
      {gettext("Most store credit first"), "credit"}
    ]
  end

  @doc """
  Puts the list in one of `order_options/1`. Two currencies have no order between
  them: so the ones who have some come first, currency by currency, the most of each on top.
  """
  @spec ordered(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def ordered(query, "name", _state), do: first(query, by_name: :asc)

  def ordered(query, "credit", _state),
    do:
      first(query,
        has_credit: :desc_nils_last,
        credit_currency: :asc_nils_last,
        credit_worth: :desc
      )

  def ordered(query, _newest, _state), do: query

  defp first(query, order), do: Ash.Query.sort(query, order, prepend?: true)

  ## Picked rows

  @doc "Whether two customers are picked, and no more, as the bar counts them: a picked one who left the list is not."
  @spec two_picked?(map()) :: boolean()
  def two_picked?(state), do: Shared.bulk_selection_count(state) == 2

  @doc "Hands the page the picked customers, to add a tag to."
  @spec picked_to_tag(term(), map()) :: :ok
  def picked_to_tag(selected, state), do: hand(:tag, selected, state)

  @doc "Hands the page the two picked customers, to merge."
  @spec picked_to_merge(term(), map()) :: :ok
  def picked_to_merge(selected, state), do: hand(:merge, selected, state)

  defp hand(what, selected, state) do
    case Picked.records(selected, state, load: [:is_erased, :has_account]) do
      {:ok, customers} ->
        send(self(), {:buyers_picked, what, customers})

      {:error, reason} ->
        Failure.log("the picked customers were not read", :error, reason, [])
        send(self(), {:buyers_picked, what, []})
    end

    :ok
  end

  ## Words

  @doc "The button of a small list that reads what is older."
  @spec older() :: String.t()
  def older, do: gettext("Show older")

  @doc "The box in place of an empty list of notes, which opens the form of the page."
  @spec first_note() :: %{text: String.t(), window: String.t()}
  def first_note do
    %{
      text: gettext("Nothing written. Press to add a note."),
      window: "commerce-customer-note-form"
    }
  end

  @doc "Whether credit is given or taken away by hand."
  @spec credit_ways() :: [{String.t(), atom()}]
  def credit_ways, do: [{gettext("Add"), :add}, {gettext("Take away"), :take}]

  @doc "Whether the credit form adds, and so asks where the credit comes from."
  @spec adds_credit?(map()) :: boolean()
  def adds_credit?(%{form: %{source: %AshPhoenix.Form{} = form}}),
    do: to_string(AshPhoenix.Form.value(form, :way)) != "take"

  def adds_credit?(_state), do: true

  @doc "The `options` of the credit form's amount."
  @spec credit_bounds(map()) :: keyword()
  def credit_bounds(state),
    do: MoneyField.options(state, kept: :amount, min: :above_zero, max: Amount.most())

  @doc "Where credit given by hand comes from."
  @spec credit_sources() :: [{String.t(), atom()}]
  def credit_sources do
    [
      {gettext("A refund, kept as credit"), :refund},
      {gettext("A gesture, to say sorry"), :gesture},
      {gettext("A gift, to say thank you"), :gift}
    ]
  end

  @doc "The button that reads the next rows."
  @spec more() :: String.t()
  def more, do: gettext("Show more")

  @doc "Under the words of a list with nobody on it."
  @spec empty_text() :: String.t()
  def empty_text,
    do: gettext("Whoever buys joins the list by themself. You can add somebody by hand too.")

  @doc "Every country, for a picker."
  @spec countries() :: [{String.t(), String.t()}]
  def countries,
    do:
      Countries.codes() |> Enum.map(&{Countries.name(&1), &1}) |> Localized.sort_by(&elem(&1, 0))

  @doc "The languages the store writes in."
  @spec languages(map()) :: [{String.t(), String.t()}]
  def languages(%{current_user: %{site_id: site_id}}) when is_binary(site_id),
    do: Enum.map(Languages.site(site_id), &{Localized.language(&1), &1})

  def languages(_state), do: []
end
