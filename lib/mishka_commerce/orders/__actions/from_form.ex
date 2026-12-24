# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Orders.Actions.FromForm do
  @moduledoc """
  What the forms of the pages Orders and One order do, as the person who sent them, in the order's own store:

  | `does:` | The form |
  |---|---|
  | `:make` | `MishkaCommerce.Orders.NewForm`: makes the order (`MishkaCommerce.Orders.Making`) |
  | `:refund` | `MishkaCommerce.Orders.RefundForm`: hands the page what was typed |
  | `:change`, `:place` | `MishkaCommerce.Orders.ChangeForm` and `PlaceForm`: what the order would cost (`MishkaCommerce.Orders.Changing.bill/2`) |

  Only `:make` writes. A sentence of the orders is said on the field it is about. What is to be sent goes the cheapest way that sends
  it: a pickup costs nothing and sends nothing, so it is never taken for one.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.Variant
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Orders.{Bill, Changing, Making, Order}
  alias MishkaCommerce.Store.StoreProfile

  @fields %{
    buyer: :email,
    lines: :variant_id,
    stock: :quantity,
    place: :country,
    line1: :line1,
    city: :city,
    code: :variant_id,
    order: :variant_id
  }
  @place [:line1, :line2, :postcode, :city, :region]

  @impl true
  def create(changeset, opts, %{actor: actor}) do
    form = struct(changeset.resource, Map.put(changeset.attributes, :id, Ash.UUID.generate()))
    run(opts[:does], form, actor)
  end

  defp run(:refund, form, _actor), do: {:ok, form}

  defp run(:make, form, actor) do
    with {:ok, site_id} <- store(form.variant_id, actor),
         :ok <- whole(form),
         {:ok, wanted} <- wanted(form, site_id),
         {:ok, made} <- Making.make(wanted, acting(actor, site_id)) do
      {:ok,
       %{
         form
         | site_id: site_id,
           order_id: made.order.id,
           number: made.order.number,
           wants_link: form.pay == "link" and Money.positive?(made.order.total),
           trouble: made.trouble
       }}
    else
      {:refuse, about, sentence} -> {:error, wrong(@fields[about], sentence)}
      {:untaxed, sentence} -> {:error, wrong(:tax, sentence)}
      {:error, "" <> sentence} -> {:error, wrong(:variant_id, sentence)}
      {:error, error} -> {:error, error}
    end
  end

  defp run(:change, form, actor) do
    asked = %{
      lines: for({id, quantity} <- form.units || %{}, do: %{line_id: id, quantity: quantity}),
      added: added(form),
      taxed_as_before: form.tax == :kept,
      seen: form.seen
    }

    weighed(form, put(asked, :delivery, form.delivery), :units, actor)
  end

  defp run(:place, form, actor) do
    place =
      form
      |> Map.take([:country, :name, :phone | @place])
      |> Map.reject(fn {_name, value} -> value in [nil, ""] end)

    asked = %{place: place, taxed_as_before: form.tax == :kept, seen: form.seen}
    weighed(form, asked, :line1, actor)
  end

  defp added(%{variant_id: nil}), do: []
  defp added(%{variant_id: id, quantity: count}), do: [%{variant_id: id, quantity: count || 1}]

  defp put(map, _name, nothing) when nothing in [nil, ""], do: map
  defp put(map, name, value), do: Map.put(map, name, value)

  defp weighed(form, asked, field, actor) do
    with {:ok, order} <- order(form.order_id, actor),
         {:ok, asked} <- Changing.builder(asked),
         {:ok, bill} <- Changing.bill(order, asked) do
      {:ok, %{form | asked: asked, more: bill.more}}
    else
      {:refuse, sentence} ->
        {:error, wrong(field, sentence)}

      {:untaxed, sentence} ->
        {:error, wrong(:tax, sentence)}

      {:error, _wrong} ->
        {:error,
         wrong(
           field,
           gettext(
             "Nothing was changed: something here does not fit. Check what you typed, and try again."
           )
         )}
    end
  end

  defp order(id, %{site_id: nil} = master),
    do: MishkaCommerce.master_get_order(id, actor: master)

  defp order(id, %{site_id: site_id} = actor),
    do: MishkaCommerce.get_order(id, actor: actor, tenant: site_id)

  defp whole(%{send: :sent} = form) do
    blank? = &(Map.get(form, &1) in [nil, ""])

    cond do
      blank?.(:line1) -> {:refuse, :line1, gettext("Write the street and the number.")}
      blank?.(:city) -> {:refuse, :city, gettext("Write the city.")}
      blank?.(:country) -> {:refuse, :place, gettext("Choose the country it goes to.")}
      true -> :ok
    end
  end

  defp whole(_handed_over), do: :ok

  defp wanted(form, site_id) do
    sent? = form.send == :sent
    {way, paid?} = paid(form.pay)

    %{
      id: form.id,
      lines: [%{variant_id: form.variant_id, quantity: form.quantity || 1}],
      sent: sent?,
      paid: paid?,
      untaxed: form.tax == :none
    }
    |> put(:email, form.email)
    |> put(:name, form.name)
    |> put(:pay, way)
    |> put(:place, place(form, site_id))
    |> Making.builder()
    |> case do
      {:ok, wanted} ->
        sent(wanted, site_id)

      {:error, wrong} ->
        {:refuse, about(wrong),
         gettext(
           "Nothing was made: something here does not fit. Check how many it is, the email and the address, and try again."
         )}
    end
  end

  defp about(wrong) do
    named = wrong |> List.wrap() |> Enum.map(&Map.get(&1, :field))

    Enum.find_value(
      [email: :buyer, name: :buyer, lines: :stock, place: :place],
      :order,
      fn {field, about} -> field in named && about end
    )
  end

  defp paid("link"), do: {nil, false}
  defp paid("later"), do: {nil, false}
  defp paid("paid:" <> way), do: {way, true}
  defp paid(way), do: {way, false}

  defp place(%{send: :sent} = form, _site_id), do: written(form, [:name, :country | @place])

  defp place(form, site_id) do
    case written(form, [:country, :region, :postcode]) do
      none when none == %{} -> nil
      %{country: _country} = place -> place
      place -> Map.put(place, :country, home(site_id))
    end
  end

  defp home(site_id) do
    StoreProfile
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> Map.fetch!(:home_country)
  end

  defp written(form, names) do
    form
    |> Map.take(names)
    |> Map.reject(fn {_name, value} -> value in [nil, ""] end)
  end

  defp sent(%{sent: false} = wanted, _site_id), do: {:ok, wanted}
  defp sent(%{place: nil}, _site_id), do: {:refuse, :place, gettext("Write where it goes first.")}

  defp sent(%{place: place, lines: lines} = wanted, site_id) do
    with {:ok, lines} <- bought(lines, site_id) do
      offers =
        lines
        |> Bill.offers(Map.from_struct(place), site_id)
        |> Enum.reject(&(&1.kind == :pickup))
        |> Enum.sort_by(& &1.price, Amount)

      case {Enum.any?(lines, & &1.delivered), offers} do
        {false, _none} -> {:ok, wanted}
        {true, [offer | _dearer]} -> {:ok, %{wanted | delivery: offer.key}}
        {true, []} -> {:refuse, :place, gettext("The store does not send this to that address.")}
      end
    end
  end

  defp bought(lines, site_id) do
    with {:refuse, sentence} <- Bill.lines(lines, site_id), do: {:refuse, :lines, sentence}
  end

  defp store(variant_id, %{site_id: site_id} = actor) do
    Variant
    |> Ash.Query.filter(id == ^variant_id)
    |> Ash.Query.select([:id, :site_id])
    |> Ash.Query.for_read(
      Reader.action(site_id, :public_read, :master_read),
      %{},
      Reader.opts(actor)
    )
    |> Ash.read_one()
    |> case do
      {:ok, %{site_id: site_id}} -> {:ok, site_id}
      _gone -> {:refuse, :lines, gettext("That product is not on sale any more.")}
    end
  end

  @doc "The options of an action run for `actor` in the store `site_id`."
  @spec acting(map(), String.t()) :: keyword()
  def acting(actor, site_id), do: Reader.acting(actor, site_id)

  @doc "The order of a form as `actor` may read it."
  @spec read(String.t(), map()) :: {:ok, Order.t()} | {:error, term()}
  def read(id, actor), do: order(id, actor)

  defp wrong(field, sentence), do: InvalidAttribute.exception(field: field, message: sentence)
end
