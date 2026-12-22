# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Buyers.Lines do
  @moduledoc """
  The words of a buyer's small lists, for their tables: a line of store credit, a note, an address, and what
  happened. A row keeps what it was and never a sentence, so each is worded here in the reader's language.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Money
  alias MishkaCommerceWeb.FieldTypes.Countries

  @doc "A line of store credit."
  @spec credit(map()) :: map()
  def credit(%{kind: kind, source: source, amount_minor: minor} = line) do
    {title, icon, tone} = credit_words(kind, source, minor)
    %{title: title, icon: icon, tone: tone, note: join([line.reason, by(line.actor)])}
  end

  defp credit_words(:by_hand, :refund, _minor), do: {gettext("A refund"), "undo", :warn}
  defp credit_words(:by_hand, :gesture, _minor), do: {gettext("A gesture"), "star", :info}
  defp credit_words(:by_hand, :gift, _minor), do: {gettext("A gift"), "gift", :ok}
  defp credit_words(:by_hand, _none, _minor), do: {gettext("Taken away"), "x", :bad}

  defp credit_words(:refund, _source, _minor),
    do: {gettext("A refund on an order"), "undo", :warn}

  defp credit_words(:spent, _source, _minor), do: {gettext("Spent on an order"), "cart", :info}
  defp credit_words(:expired, _source, _minor), do: {gettext("Its time was over"), "clock", :mute}

  defp credit_words(:moved, _source, minor) when minor > 0,
    do: {gettext("From a merged account"), "link", :info}

  defp credit_words(:moved, _source, _minor),
    do: {gettext("Moved to a merged account"), "link", :mute}

  @doc "What a line of store credit adds or takes, as money."
  @spec credit_money(map()) :: Money.t()
  def credit_money(%{amount_minor: minor, currency: currency}) do
    {:ok, money} = Money.new(minor, currency)
    money
  end

  @doc "A note of the staff's, with who wrote it and when."
  @spec note(map()) :: map()
  def note(%{text: text, author: author, inserted_at: at}),
    do: %{title: text, note: join([by(author), Localized.ago(at)])}

  @doc "An address on one line, with what it is used for."
  @spec address(map()) :: map()
  def address(address), do: %{title: one_line(address), note: address_note(address)}

  @doc "The words of an address: street, town, postcode and country."
  @spec one_line(map()) :: String.t()
  def one_line(%{country: country} = address) do
    town = [address.postcode, address.city] |> Enum.filter(&filled?/1) |> Enum.join(" ")

    [address.line1, address.line2, town, address.region, country && Countries.name(country)]
    |> Enum.filter(&filled?/1)
    |> Localized.list(list_style: :unit)
  end

  defp address_note(%{default_ship: true, default_bill: true}),
    do: gettext("For parcels and for invoices")

  defp address_note(%{default_ship: true}), do: gettext("For parcels")
  defp address_note(%{default_bill: true}), do: gettext("For invoices")
  defp address_note(_other), do: nil

  @doc "One thing that happened, for the timeline."
  @spec happened(map(), map()) :: map()
  def happened(%{kind: kind, facts: facts, actor: actor, inserted_at: at}, _state) do
    {title, icon, tone} = event(kind, facts)

    %{
      title: title,
      icon: icon,
      tone: tone,
      note: by(actor),
      at: Localized.ago(at),
      at_full: at
    }
  end

  @doc "What happened, as a title with its icon and tone."
  @spec event(atom(), map()) :: {String.t(), String.t(), atom()}
  def event(:added, _facts), do: {gettext("Added by your team"), "user", :mute}
  def event(:claimed, _facts), do: {gettext("Made an account"), "user", :ok}
  def event(:changed, _facts), do: {gettext("Their details were changed"), "edit", :mute}
  def event(:tagged, _facts), do: {gettext("Got a tag"), "tag", :mute}
  def event(:untagged, _facts), do: {gettext("A tag was removed"), "tag", :mute}
  def event(:noted, _facts), do: {gettext("A note was written"), "edit", :mute}
  def event(:blocked, _facts), do: {gettext("Blocked"), "lock", :bad}
  def event(:unblocked, _facts), do: {gettext("The block was lifted"), "check", :ok}
  def event(:tax_number, _facts), do: {gettext("The tax number was changed"), "percent", :mute}
  def event(:tax_stopped, _facts), do: {gettext("No tax on their orders"), "percent", :info}
  def event(:tax_charged, _facts), do: {gettext("Tax on their orders again"), "percent", :info}

  def event(:credit_given, facts),
    do: {gettext("Got {$amount} of store credit", amount: amount(facts)), "coin", :ok}

  def event(:credit_taken, facts),
    do:
      {gettext("{$amount} of store credit was taken away", amount: amount(facts)), "coin", :warn}

  def event(:credit_refund, facts),
    do: {gettext("Got {$amount} back as store credit", amount: amount(facts)), "undo", :warn}

  def event(:credit_spent, facts),
    do: {gettext("Spent {$amount} of store credit", amount: amount(facts)), "cart", :info}

  def event(:credit_expired, facts) do
    words = gettext("{$amount} of store credit was not used in time", amount: amount(facts))
    {words, "clock", :mute}
  end

  def event(:agreed, %{"consent" => "sms"}), do: {gettext("Said yes to messages"), "chat", :ok}
  def event(:agreed, _facts), do: {gettext("Said yes to emails"), "mail", :ok}

  def event(:withdrew, %{"consent" => "sms"}),
    do: {gettext("Wants no more messages"), "chat", :warn}

  def event(:withdrew, _facts), do: {gettext("Wants no more emails"), "mail", :warn}
  def event(:address, _facts), do: {gettext("An address was changed"), "home", :mute}
  def event(:merged, _facts), do: {gettext("Merged with another account"), "link", :info}

  defp amount(%{"amount_minor" => minor, "currency" => currency}) do
    {:ok, money} = Money.new(abs(minor), currency)
    Money.format(money)
  end

  defp by(%{name: name}) when is_binary(name) and name != "",
    do: gettext("By {$name}", name: name)

  defp by(_nobody), do: nil

  defp join(parts) do
    case Enum.filter(parts, &filled?/1) do
      [] -> nil
      parts -> Enum.join(parts, " · ")
    end
  end

  defp filled?(text), do: is_binary(text) and text != ""
end
