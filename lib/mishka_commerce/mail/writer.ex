# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Writer do
  @moduledoc """
  Writes an email: from its kind, the words of the store and what it is about to a `MishkaCommerce.Mail.Sheet`, with every
  amount, day and word in the language of its reader.

  The whole email is in one language: the one its text was found in (`MishkaCommerce.Mail.Templates.words/4`). A reader of a
  region of it, `es-MX`, gets the amounts of that region.

  The small words, "Total" or "See the order", are `MishkaCommerce.Mail.Words`.
  """

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Mail, as: Mailer
  alias MishkaCmsCore.Runtime.Media.Derivatives
  alias MishkaCommerce.Catalogue.Look
  alias MishkaCommerce.{Failure, Pay}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Mail.{Amounts, Braces, Kind, Links, Sheet, Templates, Words}
  alias MishkaCommerce.Orders.Facts
  alias MishkaCommerceWeb.Shared.StoreName

  @typedoc """
  What an email is about. `order` has its lines; `bought` stands for it in a sample. `words` are values for the words in braces
  that the caller knows.
  """
  @type about :: %{
          :site_id => String.t(),
          :language => String.t(),
          optional(:name) => String.t() | nil,
          optional(:order) => struct() | nil,
          optional(:parcel) => struct() | nil,
          optional(:bought) => %{lines: [map()], rows: [map()]},
          optional(:customer) => struct() | nil,
          optional(:link) => String.t() | nil,
          optional(:words) => %{String.t() => String.t()},
          optional(:days) => pos_integer(),
          optional(:button) => String.t() | nil,
          optional(:stop) => %{href: String.t(), at_once: String.t()} | nil,
          optional(:test) => boolean(),
          optional(:sample) => boolean()
        }

  @doc """
  Puts the store's words into the email `kind`: `:error` when a plugin that fills a word failed. `words` are those of
  `MishkaCommerce.Mail.Templates.words/4`, or what somebody is typing.
  """
  @spec sheet(Kind.t(), Templates.words(), String.t() | nil, about()) ::
          {:ok, Sheet.t()} | {:error, term()}
  def sheet(kind, words, code, %{site_id: site_id} = about) do
    language = spoken(about.language, words.language)

    Words.speaking(language, site_id, fn ->
      with {:ok, values} <- values(kind, words, about, language) do
        heading = Braces.fill(words.heading, values)

        %{
          language: language,
          subject: subject(heading, about),
          heading: heading,
          greeting: greeting(called(about[:name])),
          text: Braces.fill(words.text, values),
          test: if(about[:test], do: Words.said(:is_a_test)),
          lines: lines(kind, about),
          rows: rows(kind, about),
          code: code(kind, code),
          button: button(about[:button] || kind.button, about[:link]),
          store: store(site_id),
          stop: stop(kind, about[:stop])
        }
        |> given()
        |> Sheet.builder()
      end
    end)
  end

  defp spoken(asked, found) do
    if base(asked) == base(found), do: asked, else: found
  end

  defp base(language), do: language |> String.split("-") |> hd()

  defp subject(heading, %{order: %{number: number}}), do: "#{heading} (#{number})"
  defp subject(heading, _about), do: heading

  @doc """
  What a buyer is called in a greeting, from the one name they typed: the first word of it. A name whose family name stands first (written
  in Han, kana or Hangul) is said whole, and so is one that starts with a title or a letter with a dot.
  """
  @spec called(String.t() | nil) :: String.t() | nil
  def called(nil), do: nil

  def called(name) do
    case String.split(name) do
      [] -> nil
      [first | _rest] = words -> if(alone?(first), do: first, else: Enum.join(words, " "))
    end
  end

  defp alone?(word), do: not (word =~ ~r/\.|[\p{Han}\p{Hiragana}\p{Katakana}\p{Hangul}]/u)

  defp greeting(name) when name in [nil, ""], do: Words.said(:hello)
  defp greeting(name), do: Words.said(:hello_name, name: name)

  defp values(kind, words, %{site_id: site_id} = about, language) do
    used = Braces.used(words.heading <> words.text)

    own =
      Map.merge(
        %{
          "name" => called(about[:name]),
          "store" => StoreName.of(site_id),
          "days" => days(about[:days])
        },
        about[:words] || %{}
      )

    kind
    |> Braces.brought(site_id)
    |> Enum.filter(&(&1.info().word in used))
    |> Enum.reduce_while({:ok, own}, fn plugin, {:ok, values} ->
      case brought(plugin, kind, about, language) do
        {:ok, value} -> {:cont, {:ok, Map.put(values, plugin.info().word, value)}}
        :error -> {:halt, {:error, {:word, plugin.info().word}}}
      end
    end)
  end

  defp brought(plugin, _kind, %{sample: true}, _language), do: {:ok, plugin.info().example}

  defp brought(plugin, kind, %{site_id: site_id} = about, language) do
    order = about[:order]

    told = %{
      email: kind.key,
      language: language,
      customer_id: about[:customer_id],
      order: order && Facts.of(order)
    }

    case Failure.guarded(plugin, :value, [told, site_id]) do
      {:ok, {:ok, value}} when is_binary(value) -> {:ok, value}
      _wrong -> :error
    end
  end

  defp days(nil), do: nil

  defp days(count) do
    {:ok, unit} = Localize.Unit.new(count, "day")
    Localize.Unit.to_string!(unit, format: :long)
  end

  ## What was bought

  @doc "What was bought, a line each, for an email whose kind shows it."
  @spec lines(map(), map()) :: [map()]
  def lines(%{items: false}, _about), do: []
  def lines(_kind, %{bought: %{lines: lines}}), do: lines

  def lines(kind, %{parcel: %{lines: lines, site_id: site_id}}) when kind.key != "delivered",
    do: for(line <- lines, do: line(line, nil, site_id))

  def lines(_kind, %{order: %{lines: lines, site_id: site_id}}),
    do:
      for(line <- Enum.sort_by(lines, & &1.position), do: line(line, Amounts.line(line), site_id))

  def lines(_kind, _about), do: []

  defp line(line, amount, site_id) do
    look = Look.kept(line.look)

    given(%{
      name: line.name,
      note: line.variant_name,
      quantity: Localized.number(line.quantity),
      amount: amount,
      photo: photo((look && look.photo) || line.image, site_id),
      color: (look && look.color) || "#e7e5de"
    })
  end

  @doc "The small picture of a line as an address that works outside the site."
  @spec photo(String.t() | nil, String.t()) :: String.t() | nil
  def photo(nil, _site_id), do: nil
  def photo(path, site_id), do: path |> Derivatives.url(:tiny) |> Links.whole(site_id)

  @doc "What an order comes to, and what else a kind says beside it."
  @spec rows(map(), map()) :: [map()]
  def rows(%{key: "credit"}, %{customer: %{} = customer}),
    do: [row(:credit, Amounts.credit(customer), true)]

  def rows(%{items: false}, _about), do: []

  def rows(kind, %{bought: %{rows: rows}} = about),
    do: Enum.reject(rows ++ more(kind, about), &is_nil/1)

  def rows(%{key: "shipped"}, %{order: %{} = order, parcel: %{} = parcel}) do
    Enum.reject(
      [
        row(:order_number, order.number),
        row(:parcel, part(parcel)),
        row(
          :courier,
          [parcel.carrier_name, parcel.service] |> Enum.reject(&is_nil/1) |> Enum.join(", ")
        ),
        row(:tracking_number, parcel.tracking_number, true),
        row(:expected, parcel.expected_at && Localized.date(parcel.expected_at))
      ],
      &is_nil/1
    )
  end

  def rows(%{key: "pickready"} = kind, %{order: %{} = order, parcel: %{} = parcel} = about) do
    said = [
      row(:order_number, order.number),
      row(:parcel, part(parcel)),
      row(:pickup_code, parcel.code, true)
    ]

    Enum.reject(said ++ more(kind, about), &is_nil/1)
  end

  def rows(kind, %{order: %{} = order} = about) do
    [
      row(:order_number, order.number),
      row(:items, differs(order) && Amounts.said(order, :items)),
      row(:discount, minus(Amounts.said(order, :discount))),
      row(:delivery, Amounts.said(order, :delivery)),
      row(:tax, Amounts.said(order, :tax)),
      row(:credit, minus(Amounts.said(order, :credit))),
      row(:total, Amounts.total(order), true)
    ]
    |> Enum.concat(more(kind, about))
    |> Enum.reject(&is_nil/1)
  end

  def rows(_kind, _about), do: []

  defp part(%{parts: parts}) when parts < 2, do: nil

  defp part(%{place: place, parts: parts}),
    do: Words.said(:parcel_of, part: Localized.number(place), parts: Localized.number(parts))

  defp differs(order), do: Amounts.said(order, :items) != Amounts.total(order)

  defp minus(nil), do: nil
  defp minus(amount), do: "−" <> amount

  defp more(%{key: "refund"}, %{order: %{} = order}),
    do: [row(:given_back, Amounts.said(order, :given_back), true)]

  defp more(%{key: key}, %{order: %{} = order}) when key in ["wait", "payfail", "paylink"],
    do: [row(:still_to_pay, Amounts.owed(order), true), how_to_pay(order)]

  defp more(%{key: "confirm"}, %{order: %{} = order}), do: [pay_there(order)]

  defp more(%{key: "pickready"}, %{order: %{delivery: delivery} = order}) do
    pickup = Shapes.at(delivery, :pickup)
    place = [Shapes.at(pickup, :name), Shapes.at(pickup, :address)]

    [
      row(:pickup_place, place |> Enum.reject(&(&1 in [nil, ""])) |> Enum.join("\n")),
      row(:hours, Shapes.at(pickup, :hours)),
      pay_there(order)
    ]
  end

  defp more(_kind, _about), do: []

  defp pay_there(%{payment_state: :on_delivery} = order), do: how_to_pay(order)
  defp pay_there(_paid), do: nil

  defp how_to_pay(%{payment_way: nil}), do: nil

  defp how_to_pay(%{payment_way: key, site_id: site_id} = order) do
    way = site_id |> Pay.ways(%{delivery: order.delivery}) |> Enum.find(&(&1.key == key))
    row(:how_to_pay, way && way.by_hand && way.buyer_text)
  end

  @doc "One line of what an order comes to, nil for a value that is not there."
  @spec row(atom(), String.t() | nil | false, boolean()) :: map() | nil
  def row(label, value, strong \\ false)
  def row(_label, value, _strong) when value in [nil, false, ""], do: nil
  def row(label, value, strong), do: %{label: Words.said(label), value: value, strong: strong}

  defp code(%{takes_code: true}, code) when is_binary(code) and code != "",
    do: %{label: Words.said(:code), value: code}

  defp code(_kind, _code), do: nil

  defp button(_label, nil), do: nil
  defp button(label, href), do: %{label: Words.said(label), href: href}

  defp stop(_kind, nil), do: nil

  defp stop(%{advert: advert?}, links) do
    why = if advert?, do: :said_yes, else: :asked_us
    Map.merge(links, %{why: Words.said(why), label: Words.said(:stop)})
  end

  defp store(site_id) do
    look = look(site_id)

    given(%{
      name: StoreName.of(site_id),
      address: address(site_id),
      logo: photo(look && look.photo, site_id),
      color: (look && look.color) || "#17161a",
      ink: (look && look.ink) || "#ffffff",
      reply: reply(site_id)
    })
  end

  defp look(site_id) do
    case profile(site_id) do
      %{look: %Look{} = look} -> look
      _none -> nil
    end
  end

  defp address(site_id) do
    case profile(site_id) do
      %{address: address, legal_name: legal} ->
        case Enum.reject([legal, address], &(&1 in [nil, ""])) do
          [] -> nil
          parts -> Enum.join(parts, ", ")
        end

      _none ->
        nil
    end
  end

  defp profile(site_id),
    do:
      MishkaCommerce.store_profile!(
        tenant: site_id,
        load: [:look],
        authorize?: false,
        not_found_error?: false
      )

  defp reply(site_id) do
    if Mailer.reply_to(site_id) ||
         String.starts_with?(Mailer.from_address(site_id), "noreply@") == false,
       do: Words.said(:answer_us),
       else: Words.said(:write_us)
  end

  defp given(map), do: Map.reject(map, fn {_field, value} -> value in [nil, ""] end)
end
