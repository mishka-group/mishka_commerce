# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Labelled do
  @moduledoc """
  Buys the label of a parcel. The plugins are asked first (`commerce:shipment:before_label`), then the courier, both before the transaction, and the answer is written in
  it. The courier is given the id of the parcel as its `reference`, so a label that was bought and not written, because the power
  went or somebody pressed twice, is the same label again and is paid once.

  A person reads why it was not bought. For a job (`wanted: true`) the reason is kept on the parcel (`label_trouble`), so somebody sees it, and nothing is tried
  again behind their back.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Changes.Happens
  alias MishkaCommerce.Delivery.{Couriers, Follow, ParcelFacts, Shipment}
  alias MishkaCommerce.{Events, PluginRun}

  @impl true
  def change(changeset, opts, _context) do
    changeset
    |> Changeset.before_transaction(&bought(&1, opts[:wanted] == true))
    |> Changeset.before_action(&labelled/1)
    |> Changeset.after_action(&said/2)
  end

  defp bought(%{valid?: false} = changeset, _wanted?), do: changeset

  defp bought(%{data: %{id: id, site_id: site_id}} = changeset, wanted?) do
    parcel = Ash.get!(Shipment, id, tenant: site_id, authorize?: false)

    case buy(changeset, parcel, wanted?) do
      {:ok, label} ->
        Changeset.set_context(changeset, %{commerce_label: {:ok, label}})

      {:error, why} when wanted? ->
        Changeset.set_context(changeset, %{commerce_label: {:trouble, why}})

      {:error, why} ->
        Changeset.add_error(changeset, elem(Follow.refused(why), 1))
    end
  end

  defp buy(changeset, %{site_id: site_id} = parcel, wanted?) do
    with :ok <- fits(parcel),
         {:ok, asked} <- asked(changeset, parcel, wanted?),
         {:ok, _payload} <-
           PluginRun.ask(
             Events.shipment_before_label(),
             %{shipment: ParcelFacts.of(parcel), carrier: asked.carrier, service: asked.service},
             site_id
           ) do
      Couriers.buy(parcel, asked)
    else
      {:refuse, sentence} -> {:error, sentence}
      {:error, sentence} -> {:error, sentence}
    end
  end

  defp asked(_changeset, parcel, true), do: Couriers.wanted(parcel)

  defp asked(changeset, _parcel, false) do
    {:ok,
     %{
       carrier: Changeset.get_argument(changeset, :from),
       service: Changeset.get_argument(changeset, :service),
       ref: Changeset.get_argument(changeset, :ref)
     }}
  end

  defp fits(%{test: true}), do: {:error, gettext("A test order buys no label.")}

  defp fits(%{way: :pickup}),
    do: {:error, gettext("The buyer fetches this one, so no courier takes it.")}

  defp fits(%{label_ref: "" <> _bought}), do: {:error, gettext("Its label is bought already.")}
  defp fits(%{state: :packed}), do: :ok
  defp fits(_left), do: {:error, gettext("This parcel left already.")}

  defp labelled(%{valid?: false} = changeset), do: changeset

  defp labelled(%{context: %{commerce_label: said}} = changeset) do
    {_order, %{data: parcel} = changeset} = Happens.locked(changeset)
    write(changeset, parcel, said)
  end

  defp write(changeset, _parcel, {:trouble, why}) do
    Changeset.force_change_attributes(changeset, %{
      label_wanted_at: nil,
      label_trouble: String.slice(why, 0, 300)
    })
  end

  defp write(changeset, %{label_ref: "" <> _bought}, {:ok, _the_same}), do: changeset

  defp write(changeset, _parcel, {:ok, label}) do
    Changeset.force_change_attributes(
      changeset,
      Map.merge(label, %{
        labelled_at: DateTime.utc_now(),
        label_wanted_at: nil,
        label_trouble: nil
      })
    )
  end

  defp said(%{context: %{commerce_label: {:ok, _label}}} = changeset, parcel) do
    if Changeset.changing_attribute?(changeset, :labelled_at) do
      about = %{kind: :label, by: :system, at: parcel.labelled_at, key: "label"}
      with {:ok, _event} <- Happens.wrote(parcel, about), do: {:ok, parcel}
    else
      {:ok, parcel}
    end
  end

  defp said(_trouble, parcel), do: {:ok, parcel}
end
