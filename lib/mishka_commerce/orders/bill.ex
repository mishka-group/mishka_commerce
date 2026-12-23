# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Bill do
  @moduledoc """
  What the lines of an order cost when a person of the store makes it or changes it: the delivery and the tax are worked out by
  the same calls as at the checkout (`MishkaCommerce.Delivery.choose/3`, `MishkaCommerce.Pay.Tax.calculate/3`).
  A line is a map with the names of `MishkaCommerce.Carts.Snapshot`.

  What cannot be sold or sent answers `{:refuse, sentence}`, for the person who asks. A provider may be asked, so nothing here
  runs inside a transaction.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Kinds, Variant}
  alias MishkaCommerce.{Delivery, Money}
  alias MishkaCommerce.Delivery.Answer
  alias MishkaCommerce.Pay.{Tax, TaxAnswer}
  alias MishkaCommerce.Plugin.ProductKind.Sold
  alias MishkaCommerce.Stock
  alias MishkaPay.Provider

  @type line :: map()
  @type refusal :: {:refuse, String.t()}

  @doc "The lines of what is picked, `%{variant_id:, quantity:}` each, at the prices of now. Each has a variant of a live product."
  @spec lines([%{variant_id: String.t(), quantity: pos_integer()}], String.t()) ::
          {:ok, [line()]} | refusal()
  def lines(picked, site_id) do
    [main | _others] = Languages.site(site_id)
    ids = Enum.map(picked, & &1.variant_id)

    variants =
      Variant
      |> Ash.Query.filter(id in ^ids and active and product.status == :live)
      |> Ash.Query.load([:product, name_in: %{language: main}, options_label: %{language: main}])
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.id, &1})

    each(picked, &line(variants[&1.variant_id], &1.quantity))
  end

  defp line(nil, _quantity), do: {:refuse, gettext("That product is not on sale any more.")}

  defp line(%{price_minor: nil, name_in: name}, _quantity),
    do: {:refuse, gettext("{$product} has no price yet.", product: name)}

  defp line(%{product: product, name_in: name} = variant, quantity) do
    sold = Sold.of(product, variant, name)

    case Kinds.can_sell(sold, quantity) do
      :ok -> {:ok, sold_line(variant, product, sold, quantity)}
      {:refuse, sentence} -> {:refuse, sentence}
    end
  end

  defp sold_line(variant, product, sold, quantity) do
    %{
      reference: variant.id,
      product_id: product.id,
      variant_id: variant.id,
      name: sold.name || variant.sku,
      variant_name: variant.options_label,
      sku: variant.sku,
      kind: product.kind,
      quantity: quantity,
      unit_minor: variant.price_minor,
      discount_minor: 0,
      tax_minor: 0,
      total_minor: variant.price_minor * quantity,
      weight_grams: variant.weight_grams,
      delivered: Kinds.needs_delivery?(sold),
      option_values: variant.option_values,
      product_data: product.kind_data,
      variant_data: variant.kind_data
    }
  end

  defp each(picked, fun) do
    picked
    |> Enum.reduce_while({:ok, []}, fn one, {:ok, lines} ->
      case fun.(one) do
        {:ok, line} -> {:cont, {:ok, [line | lines]}}
        {:refuse, sentence} -> {:halt, {:refuse, sentence}}
      end
    end)
    |> case do
      {:ok, lines} -> {:ok, Enum.reverse(lines)}
      refusal -> refusal
    end
  end

  @doc """
  Why an order of these lines was refused, for the person who made it: how many are left of what there is too little of. `error` when it
  was something else. `kept` has the units the order holds already, by variant. A buyer is never told the number.
  """
  @spec short([line()], term(), String.t(), %{String.t() => pos_integer()}) :: term()
  def short(lines, error, site_id, kept \\ %{}) do
    wanted = Enum.filter(lines, &is_binary(&1.variant_id))
    free = Stock.free(Enum.map(wanted, & &1.variant_id), site_id)

    Enum.find_value(wanted, error, fn %{variant_id: id, quantity: quantity, name: name} ->
      left = (free[id] || 0) + Map.get(kept, id, 0)

      if short?(error) and left < quantity do
        {:refuse,
         gettext(
           ".input {$left :number}\n.match $left\none {{Only {$left} of {$product} is left.}}\n* {{Only {$left} of {$product} are left.}}",
           left: left,
           product: name
         )}
      end
    end)
  end

  defp short?({:error, %Ash.Error.Invalid{errors: errors}}), do: Enum.any?(errors, &short?/1)
  defp short?(%Stock.Short{}), do: true
  defp short?(%InvalidChanges{fields: [:lines]}), do: true
  defp short?(_another), do: false

  @doc "The delivery `key` for these lines to `place`, at its price of now. `nil` for lines that need none."
  @spec delivery([line()], map(), String.t() | nil, String.t()) ::
          {:ok, %{delivery: map() | nil, delivery_minor: non_neg_integer()}} | refusal()
  def delivery(lines, place, key, site_id) do
    cond do
      not Enum.any?(lines, & &1.delivered) -> {:ok, %{delivery: nil, delivery_minor: 0}}
      key == nil -> {:refuse, gettext("Choose how it is sent.")}
      true -> chosen(lines, place, key, site_id)
    end
  end

  defp chosen(lines, place, key, site_id) do
    case Delivery.choose(asked(lines, place, site_id), key, seen_minor: -1) do
      {:ok, offer} -> {:ok, Answer.to_snapshot(offer)}
      {:changed, %{offer: offer}} -> {:ok, Answer.to_snapshot(offer)}
      {:again, sentence} -> {:refuse, sentence}
      {:refuse, sentence} -> {:refuse, sentence}
      {:error, _wrong} -> {:refuse, gettext("Write where it goes first: at least the country.")}
    end
  end

  @doc "The ways these lines can be sent to `place`, each with its price."
  @spec offers([line()], map(), String.t()) :: [struct()]
  def offers(lines, place, site_id) do
    case Delivery.offers(asked(lines, place, site_id)) do
      {:ok, %{offers: offers}} -> Enum.reject(offers, &(&1.estimate or &1.depends_on != nil))
      _none -> []
    end
  end

  defp asked(lines, place, site_id) do
    names = [:variant_id, :kind, :quantity, :unit_minor, :discount_minor, :weight_grams]

    (place || %{})
    |> Map.take([:country, :region, :city, :line1, :line2, :postcode])
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
    |> Map.merge(%{
      site_id: site_id,
      lines: Enum.map(lines, &Map.take(&1, [:delivered | names]))
    })
  end

  @doc """
  The lines with their tax, and the tax of all of it. `about` has the `:site_id`, the `:id` of the order, the `:currency`, the
  `:place`, `:no_tax`, `:delivery_minor` and `:instead`. A store with no tax service answers `:off`.

  A service that does not answer never makes a sale free of tax by itself: it is `:untaxed`, with the sentence that says what the person can choose
  `:instead`. `:left_out` is that they chose to charge none, so no service is asked.
  """
  @spec tax([line()], map()) ::
          {:ok,
           %{lines: [line()], tax_minor: non_neg_integer(), tax_included: boolean(), tax: map()}}
          | :off
          | {:untaxed, String.t()}
  def tax(lines, %{instead: :left_out}), do: {:ok, untaxed(lines)}

  def tax(lines, %{site_id: site_id, currency: currency} = about) do
    asked = %{
      cart_id: about.id,
      currency: currency,
      no_tax: about.no_tax,
      address: address(about.place),
      delivery: money(about.delivery_minor, currency),
      lines:
        for line <- lines do
          %{
            reference: line.reference,
            amount: money(line.total_minor, currency),
            quantity: line.quantity,
            tax_code: nil
          }
        end
    }

    case Tax.calculate(site_id, asked) do
      {:ok, answer} -> {:ok, taxed(lines, answer)}
      {:off, _sentence} -> :off
      {:error, sentence} -> {:untaxed, no_tax(sentence, about)}
    end
  end

  defp untaxed(lines) do
    %{
      lines: Enum.map(lines, &%{&1 | tax_minor: 0}),
      tax_minor: 0,
      tax_included: false,
      tax: %{service: nil, provider: nil, ref: nil, free: false, left_out: true}
    }
  end

  defp no_tax(sentence, %{site_id: site_id, instead: instead} = about) do
    [
      gettext("The tax could not be worked out, so nothing was done."),
      said(Tax.account(site_id), sentence),
      if(about.place[:postcode] in [nil, ""],
        do: gettext("Many tax services need a postcode, so write one first.")
      ),
      way_out(instead),
      gettext("To repair it, open Payments, Tax.")
    ]
    |> Enum.filter(& &1)
    |> Enum.join(" ")
  end

  defp said({:ok, %{provider: provider, key_set: :test}}, sentence),
    do:
      gettext("{$provider}, with its test keys, says: {$reason}",
        provider: Provider.label_of(provider),
        reason: sentence
      )

  defp said({:ok, %{provider: provider}}, sentence),
    do:
      gettext("{$provider} says: {$reason}",
        provider: Provider.label_of(provider),
        reason: sentence
      )

  defp said(_another_service, sentence), do: sentence

  defp way_out(:kept),
    do: gettext("Or choose “As this order was taxed” under Tax, and it goes on.")

  defp way_out(_new_order),
    do: gettext("Or choose “No tax on this order” under Tax, and it is made without.")

  defp taxed(lines, %TaxAnswer{} = answer) do
    %{
      lines: Enum.map(lines, &%{&1 | tax_minor: TaxAnswer.of_line(answer, &1.reference)}),
      tax_minor: answer.tax_minor,
      tax_included: answer.in_prices,
      tax: Map.take(answer, [:service, :provider, :ref, :free])
    }
  end

  defp address(place) do
    %{
      country: place[:country],
      postal_code: place[:postcode],
      state: place[:region],
      city: place[:city],
      line1: place[:line1]
    }
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
  end

  defp money(minor, currency) do
    {:ok, money} = Money.new(minor, currency)
    money
  end
end
