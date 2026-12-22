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
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Money
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias MishkaCommerceWeb.Shared.DoneBy

  @doc "A line of store credit."
  @spec credit(map()) :: map()
  def credit(%{kind: kind, source: source, amount_minor: minor} = line) do
    {title, icon, tone} = credit_words(kind, source, minor)

    %{
      title: title,
      icon: icon,
      tone: tone,
      note: Bidi.dotted([line.reason, DoneBy.by(credited(line))])
    }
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

  # A refund on an order and a balance whose time was over are written by the shop itself.
  defp credited(%{done_by: nil, kind: kind}) when kind in [:refund, :expired], do: :system
  defp credited(%{done_by: person}), do: person

  @doc "What a line of store credit adds or takes, as money."
  @spec credit_money(map()) :: Money.t()
  def credit_money(%{amount_minor: minor, currency: currency}) do
    {:ok, money} = Money.new(minor, currency)
    money
  end

  @doc "A note of the staff's, with who wrote it and when."
  @spec note(map()) :: map()
  def note(%{text: text, done_by: person, inserted_at: at}),
    do: %{title: text, note: Bidi.dotted([DoneBy.by(person), Localized.ago(at)])}

  @doc "An address on one line, with what it is used for."
  @spec address(map()) :: map()
  def address(address), do: %{title: one_line(address), note: address_note(address)}

  @doc "The words of an address: street, town, postcode and country, each kept in its own direction."
  @spec one_line(map()) :: String.t() | nil
  def one_line(%{country: country} = address) do
    Bidi.listed([
      address.line1,
      address.line2,
      [address.postcode, address.city],
      address.region,
      country && Countries.name(country)
    ])
  end

  @doc "A city and its country, or nil without a city."
  @spec place(map()) :: String.t() | nil
  def place(%{city: city, country: country}) when is_binary(city) and city != "",
    do: Bidi.listed([city, country && Countries.name(country)])

  def place(_nowhere), do: nil

  defp address_note(%{default_ship: true, default_bill: true}),
    do: gettext("For parcels and for invoices")

  defp address_note(%{default_ship: true}), do: gettext("For parcels")
  defp address_note(%{default_bill: true}), do: gettext("For invoices")
  defp address_note(_other), do: nil

  @doc "One thing that happened, for the timeline."
  @spec happened(map(), map()) :: map()
  def happened(%{kind: kind, facts: facts, done_by: person, inserted_at: at}, _state) do
    {title, icon, tone} = event(kind, facts)
    person = person || by_itself(kind, facts)

    %{
      title: if(kind == :added, do: added(person), else: title),
      icon: icon,
      tone: tone,
      note: Bidi.dotted([how(kind, facts), DoneBy.by(person)]),
      at: Localized.ago(at),
      at_full: at
    }
  end

  # What a buyer does in the shop is written by the system too, and is not the system's doing.
  defp by_itself(kind, %{"by" => "system"})
       when kind not in [:claimed, :credit_spent, :agreed, :withdrew],
       do: :system

  defp by_itself(kind, _facts) when kind in [:credit_refund, :credit_expired], do: :system
  defp by_itself(_kind, _facts), do: nil

  defp added(nil), do: gettext("Added by your team")
  defp added(:system), do: gettext("Added by the system")
  defp added(_person), do: gettext("Added by hand")

  @doc "What happened, as a title with its icon and tone."
  @spec event(atom(), map()) :: {String.t(), String.t(), atom()}
  def event(:added, _facts), do: {gettext("Added by hand"), "user", :mute}
  def event(:claimed, _facts), do: {gettext("Made an account"), "user", :ok}
  def event(:changed, _facts), do: {gettext("Their details were changed"), "edit", :mute}

  def event(:tagged, %{"tag" => tag}) when is_binary(tag),
    do: {gettext("Got the tag \"{$tag}\"", tag: tag), "tag", :mute}

  def event(:untagged, %{"tag" => tag}) when is_binary(tag),
    do: {gettext("The tag \"{$tag}\" was removed", tag: tag), "tag", :mute}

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

  def event(:address, %{"did" => "added"}), do: {gettext("An address was added"), "home", :mute}

  def event(:address, %{"did" => "removed"}),
    do: {gettext("An address was removed"), "home", :mute}

  def event(:address, %{"did" => "main"}),
    do: {gettext("Parcels go to another address"), "home", :mute}

  def event(:address, _facts), do: {gettext("An address was changed"), "home", :mute}
  def event(:merged, _facts), do: {gettext("Merged with another account"), "link", :info}

  defp amount(%{"amount_minor" => minor, "currency" => currency}) do
    {:ok, money} = Money.new(abs(minor), currency)
    Money.format(money)
  end

  # How it came about, for the line under the title. What a field held is on no line.
  defp how(:changed, %{"fields" => fields}) when is_list(fields),
    do: fields |> Enum.map(&field/1) |> Enum.reject(&is_nil/1) |> Localized.list()

  defp how(kind, %{"source" => source}) when kind in [:agreed, :withdrew] and is_binary(source),
    do: source(source)

  defp how(:credit_given, %{"source" => "refund"}), do: gettext("A refund, kept as credit")
  defp how(:credit_given, %{"source" => "gesture"}), do: gettext("As a gesture")
  defp how(:credit_given, %{"source" => "gift"}), do: gettext("As a gift")
  defp how(:credit_spent, _facts), do: gettext("At the checkout")
  defp how(:claimed, _facts), do: gettext("They proved the email is theirs")
  defp how(:blocked, _facts), do: gettext("The checkout takes no order from them")
  defp how(:unblocked, _facts), do: gettext("They can order again")
  defp how(:merged, _facts), do: gettext("What the other one had is here now")

  defp how(kind, _facts) when kind in [:tax_stopped, :tax_charged],
    do: gettext("From their next order on")

  defp how(_kind, _facts), do: nil

  defp field("name"), do: gettext("Name")
  defp field("local_name"), do: gettext("Name in their own script")
  defp field("email"), do: gettext("Email")
  defp field("phone"), do: gettext("Phone")
  defp field("language"), do: gettext("Language")
  defp field(_gone), do: nil

  @doc "Where somebody said yes to news, or took it back."
  @spec source(atom() | String.t()) :: String.t() | nil
  def source(source) when is_atom(source), do: source(Atom.to_string(source))
  def source("checkout"), do: gettext("At the checkout")
  def source("account"), do: gettext("On their account page")
  def source("staff"), do: gettext("Told to your team")
  def source("import"), do: gettext("From a file")
  def source("link"), do: gettext("By a link in an email")
  def source(_unknown), do: nil
end
