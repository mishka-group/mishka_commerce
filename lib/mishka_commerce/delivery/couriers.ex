# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Couriers do
  @moduledoc """
  Asks the couriers of a store for its parcels (`MishkaCommerce.Plugin.Carrier`): what a parcel would cost, a label, its paper, news, and a word when something went
  wrong. Every answer is read before it is believed, a courier that hangs is stopped after ten seconds, and one that fails is a sentence for the person who asked.

  They call another service, so nothing here runs inside a transaction.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Delivery.{Box, Request, ShipmentLine}
  alias MishkaCommerce.Delivery.Calculations.GoesTo
  alias MishkaCommerce.{Failure, PluginRun, Plugins, Settings}
  alias MishkaCommerce.Helpers.Shapes
  alias MishkaCommerce.Orders.{Order, OrderLine}
  alias MishkaCommerce.Plugin.Carrier
  alias MishkaCommerce.Plugin.Carrier.{Label, Offer, Parcel}
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaGervaz.Messages

  @limit 10_000
  @place [:country, :region, :city, :line1, :line2, :postcode]

  @typedoc "Which label of which courier: its key, the service, and what it calls the price it gave."
  @type asked :: %{carrier: String.t(), service: String.t(), ref: String.t() | nil}

  @doc "The courier with this key, when it is on in the store."
  @spec fetch(String.t() | nil, String.t()) :: {:ok, module()} | :error
  def fetch(nil, _site_id), do: :error

  def fetch(key, site_id) do
    case Plugins.fetch(Carrier, key, site_id) do
      {:ok, plugin} -> {:ok, plugin}
      _off_or_gone -> :error
    end
  end

  @doc "The couriers of the store that sell a label."
  @spec selling(String.t()) :: [module()]
  def selling(site_id), do: Carrier |> Plugins.all(site_id) |> Enum.filter(&can?(&1, :label))

  @doc "Whether the courier of the parcel can be asked where it is."
  @spec follows?(struct()) :: boolean()
  def follows?(%{carrier: key, site_id: site_id}) do
    case fetch(key, site_id) do
      {:ok, plugin} -> can?(plugin, :scans)
      :error -> false
    end
  end

  defp can?(plugin, function),
    do: Code.ensure_loaded?(plugin) and function_exported?(plugin, function, 1)

  @doc "What a parcel has of its courier as it is packed: the one the buyer picked, for one that is not fetched."
  @spec of_order(struct()) :: map()
  def of_order(%{delivery: delivery, site_id: site_id}) do
    name = Shapes.at(delivery, :carrier)

    case picked(delivery) do
      {key, service} ->
        carrier = if match?({:ok, _plugin}, fetch(key, site_id)), do: key
        %{carrier: carrier, carrier_name: name, service: Shapes.at(delivery, :name) || service}

      nil ->
        %{carrier_name: name, service: nil}
    end
  end

  @doc "The courier and the service the buyer picked, by the key of the way (`carrier:KEY:SERVICE`)."
  @spec picked(map() | nil) :: {String.t(), String.t()} | nil
  def picked(delivery) do
    with "carrier:" <> rest <- to_string(Shapes.at(delivery, :key)),
         [key, service] <- String.split(rest, ":", parts: 2),
         do: {key, service},
         else: (_another_way -> nil)
  end

  @doc "The label a job may buy for the parcel without asking a person: that of the courier the buyer picked and paid for."
  @spec wanted(struct()) :: {:ok, asked()} | {:error, String.t()}
  def wanted(%{order_id: order_id, site_id: site_id}) do
    %{delivery: delivery} = order(order_id, site_id)

    with {key, service} <- picked(delivery),
         true <- Shapes.at(delivery, :needs_label) != false,
         {:ok, plugin} <- fetch(key, site_id),
         true <- can?(plugin, :label) do
      {:ok, %{carrier: key, service: service, ref: Shapes.at(delivery, :ref)}}
    else
      _no_label ->
        {:error,
         gettext(
           "The way the buyer picked has no label to buy. Pick a courier, or type the number."
         )}
    end
  end

  @doc "What the couriers take for this parcel now, the cheapest first, and which of them could not say."
  @spec offers(struct()) :: %{offers: [map()], failed: [String.t()]}
  def offers(%{site_id: site_id} = parcel) do
    request = request(parcel)

    answers =
      site_id
      |> selling()
      |> Enum.map(fn plugin -> {plugin, guarded(plugin, :rates, [request])} end)

    offers =
      for {plugin, {:ok, {:ok, offers}}} when is_list(offers) <- answers,
          offer <- offers,
          {:ok, %Offer{needs_label: true} = offer} <- [read(Offer, offer)] do
        %{key: key, label: label} = plugin.info()

        offer
        |> Map.take([:service, :name, :takes, :price, :ref])
        |> Map.merge(%{carrier: key, carrier_name: label})
      end

    failed =
      for {plugin, answer} <- answers,
          not match?({:ok, {:ok, _offers}}, answer),
          do: plugin.info().label

    %{offers: Enum.sort_by(offers, & &1.price, MishkaCommerce.Amount), failed: failed}
  end

  @doc "Buys the label, and answers what the parcel keeps of it."
  @spec buy(struct(), asked()) :: {:ok, map()} | {:error, String.t()}
  def buy(%{site_id: site_id} = parcel, %{carrier: key, service: service} = asked) do
    with {:ok, plugin} <- on(key, site_id),
         true <- can?(plugin, :label) || {:error, gettext("This courier sells no label here.")},
         {:ok, order} <- wanting(parcel, asked),
         {:ok, answer} <- answered(plugin, :label, [order]) do
      case read(Label, answer) do
        {:ok, label} -> {:ok, kept(label, plugin, service)}
        :error -> {:error, no_sense(plugin)}
      end
    end
  end

  defp kept(label, plugin, service) do
    %{key: key, label: name} = plugin.info()

    %{
      carrier: key,
      carrier_name: name,
      service: label.name || service,
      label_ref: label.ref,
      label_cost: label.cost,
      tracking_number: String.replace(label.number, ~r/\s+/, ""),
      tracking_url: label.url || page(plugin, label.number),
      expected_at: label.expected_at
    }
  end

  defp on(key, site_id) do
    with {:ok, plugin} <- fetch(key, site_id),
         {:ok, :on} <- guarded(plugin, :state, [site_id]) do
      {:ok, plugin}
    else
      {:ok, {:off, why}} when is_binary(why) -> {:error, why}
      _off -> {:error, gettext("This courier is not on in your store.")}
    end
  end

  defp wanting(%{order_id: order_id, site_id: site_id} = parcel, asked) do
    order = order(order_id, site_id)

    Label.Wanted.builder(%{
      reference: parcel.id,
      service: asked.service,
      ref: asked[:ref],
      name: GoesTo.of(order)[:name],
      signature: signature?(parcel, order),
      request: request(parcel)
    })
    |> case do
      {:ok, wanted} ->
        {:ok, wanted}

      {:error, _errors} ->
        {:error,
         gettext("The address of this order is not whole. Open the order and look at it.")}
    end
  end

  defp signature?(%{site_id: site_id} = parcel, order) do
    from = Settings.get("commerce.delivery.signature_from", site_id)

    Settings.get("commerce.delivery.signature", site_id) == true and is_integer(from) and
      Decimal.compare(value(parcel, order).amount, from) == :gt
  end

  defp value(%{id: id, site_id: site_id}, %{total: total}) do
    packed = lines(id, site_id)
    ids = Enum.map(packed, & &1.order_line_id)

    units =
      OrderLine
      |> Ash.Query.filter(id in ^ids)
      |> Ash.read!(tenant: site_id, authorize?: false)
      |> Map.new(&{&1.id, &1.unit})

    for line <- packed, unit = units[line.order_line_id], reduce: Money.zero(total) do
      sum -> Money.add!(sum, Money.mult!(unit, line.quantity))
    end
  end

  @doc "What a courier is asked about a parcel: where it goes, what it weighs, and its box."
  @spec request(struct()) :: Request.t()
  def request(%{site_id: site_id, id: id} = parcel) do
    order = order(parcel.order_id, site_id)
    box = box(parcel)
    lines = lines(id, site_id)

    place =
      for name <- @place,
          value = Shapes.at(order.ship_to, name),
          value != "",
          into: %{},
          do: {name, value}

    {:ok, request} =
      place
      |> Map.merge(%{
        site_id: site_id,
        currency: to_string(order.total.currency),
        weight_grams: parcel.weight_grams,
        items: Enum.sum_by(lines, & &1.quantity),
        subtotal: value(parcel, order),
        ship_from: ship_from(site_id),
        parcels: [
          Map.merge(box, %{reference: id}) |> filled(%{weight_grams: parcel.weight_grams})
        ]
      })
      |> filled(%{box: if(box == %{}, do: nil, else: box)})
      |> Map.reject(fn {_name, value} -> is_nil(value) end)
      |> Request.builder()

    request
  end

  defp filled(map, more),
    do: Map.merge(map, Map.reject(more, fn {_name, value} -> is_nil(value) end))

  defp box(%{box_id: nil}), do: %{}

  defp box(%{box_id: id, site_id: site_id}) do
    case Ash.get!(Box, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      nil ->
        %{}

      box ->
        box
        |> Map.take([:length_mm, :width_mm, :height_mm])
        |> Map.reject(fn {_name, value} -> is_nil(value) end)
    end
  end

  defp ship_from(site_id) do
    StoreProfile
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> MishkaCommerce.Delivery.Facts.sender()
  end

  @doc "The label again, as the courier made it, to print."
  @spec paper(struct()) :: {:ok, %{type: String.t(), body: binary()}} | {:error, String.t()}
  def paper(%{label_ref: nil}), do: {:error, gettext("This parcel has no label of a courier.")}

  def paper(%{carrier: key, site_id: site_id} = parcel) do
    with {:ok, plugin} <- on(key, site_id),
         true <- can?(plugin, :paper) || {:error, gettext("Print this label at the courier.")},
         {:ok, answer} <- answered(plugin, :paper, [Parcel.of(parcel)]) do
      case answer do
        %{type: type, body: <<_first, _rest::binary>> = body}
        when type in ["application/pdf", "image/png"] ->
          {:ok, %{type: type, body: body}}

        _no_paper ->
          {:error, no_sense(plugin)}
      end
    end
  end

  @doc "What the courier says of the parcel by now, for `MishkaCommerce.Delivery.Tracking`."
  @spec scans(struct()) :: {:ok, [map()]} | {:error, String.t()}
  def scans(%{carrier: key, site_id: site_id} = parcel) do
    with {:ok, plugin} <- on(key, site_id),
         true <- can?(plugin, :scans) || {:error, gettext("This courier cannot be asked.")},
         {:ok, scans} <- answered(plugin, :scans, [Parcel.of(parcel)]) do
      if is_list(scans),
        do: {:ok, Enum.filter(scans, &is_map/1)},
        else: {:error, no_sense(plugin)}
    end
  end

  @doc "Tells the courier of a parcel something. One that takes no message is told by a person."
  @spec tell(struct(), Carrier.message()) :: :ok | {:error, String.t()}
  def tell(%{carrier: key, site_id: site_id} = parcel, message) do
    case fetch(key, site_id) do
      {:ok, plugin} -> told(plugin, parcel, message)
      :error -> :ok
    end
  end

  defp told(plugin, parcel, message) do
    if Code.ensure_loaded?(plugin) and function_exported?(plugin, :hear, 2) do
      case guarded(plugin, :hear, [Parcel.of(parcel), message]) do
        {:ok, :ok} -> :ok
        {:ok, {:error, sentence}} when is_binary(sentence) -> {:error, sentence}
        _failed -> {:error, no_answer(plugin)}
      end
    else
      :ok
    end
  end

  @doc "Whether the courier of the parcel takes a message from the store itself."
  @spec hears?(struct()) :: boolean()
  def hears?(%{carrier: key, site_id: site_id}) do
    case fetch(key, site_id) do
      {:ok, plugin} -> Code.ensure_loaded?(plugin) and function_exported?(plugin, :hear, 2)
      :error -> false
    end
  end

  @doc "The page of the courier for one of its numbers, nil when it has none or answers no `https` address."
  @spec page(struct() | module(), String.t()) :: String.t() | nil
  def page(%{carrier: key, site_id: site_id}, number) do
    case fetch(key, site_id) do
      {:ok, plugin} -> page(plugin, number)
      :error -> nil
    end
  end

  def page(plugin, number) when is_atom(plugin) do
    with true <- can?(plugin, :page),
         {:ok, "https://" <> _rest = url} <- Failure.guarded(plugin, :page, [number]),
         true <- url =~ ~r/\A\S{1,500}\z/ do
      url
    else
      _no_page -> nil
    end
  end

  defp answered(plugin, function, arguments) do
    case guarded(plugin, function, arguments) do
      {:ok, {:ok, answer}} -> {:ok, answer}
      {:ok, {:error, sentence}} when is_binary(sentence) -> {:error, sentence}
      {:ok, _another} -> {:error, no_sense(plugin)}
      :error -> {:error, no_answer(plugin)}
    end
  end

  defp guarded(plugin, function, arguments) do
    ask = Messages.in_caller_locale(fn -> Failure.guarded(plugin, function, arguments) end)
    task = Task.Supervisor.async_nolink(PluginRun.supervisor(), ask)

    case Task.yield(task, @limit) || Task.shutdown(task, :brutal_kill) do
      {:ok, answer} -> answer
      _slow_or_dead -> :error
    end
  end

  defp read(shape, answer) when is_map(answer) do
    case shape.builder(answer) do
      {:ok, read} -> {:ok, read}
      {:error, _errors} -> :error
    end
  end

  defp read(_shape, _no_map), do: :error

  defp no_sense(plugin),
    do:
      gettext("{$courier} gave an answer nobody can read. Nothing was written.",
        courier: plugin.info().label
      )

  defp no_answer(plugin),
    do: gettext("{$courier} did not answer. Try again in a moment.", courier: plugin.info().label)

  defp order(id, site_id), do: Ash.get!(Order, id, tenant: site_id, authorize?: false)

  defp lines(shipment_id, site_id) do
    ShipmentLine
    |> Ash.Query.filter(shipment_id == ^shipment_id)
    |> Ash.Query.sort(position: :asc)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end
end
