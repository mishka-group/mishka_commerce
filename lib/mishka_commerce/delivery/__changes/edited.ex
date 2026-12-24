# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Edited do
  @moduledoc """
  A fact of a parcel a person types: `:number`, its courier with the number of the parcel, `:weight`, its box and what it weighs, and `:wanted`, that a label is to be
  bought. The parcel is locked and read again first, so nothing is typed over one that left or whose label was bought meanwhile.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Changes.{Happens, Packed}
  alias MishkaCommerce.Delivery.{Couriers, Follow, Quiet}

  @numbered [:packed, :on_its_way, :out, :lost]

  @impl true
  def change(changeset, opts, _context),
    do: Changeset.before_action(changeset, &edited(&1, opts[:what]))

  defp edited(%{valid?: false} = changeset, _what), do: changeset

  defp edited(changeset, what) do
    {_order, %{data: parcel} = changeset} = Happens.locked(changeset)

    with :ok <- may(what, parcel),
         {:ok, facts} <- facts(what, changeset, parcel) do
      Changeset.force_change_attributes(changeset, facts)
    else
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  defp may(_what, %{way: :pickup}),
    do: Follow.refused(gettext("The buyer fetches this one, so no courier takes it."), :state)

  defp may(:number, %{state: state, label_ref: nil}) when state in @numbered, do: :ok
  defp may(what, %{state: :packed, label_ref: nil}) when what != :number, do: :ok

  defp may(_what, %{label_ref: "" <> _bought}),
    do: Follow.refused(gettext("Its label is bought already, so this stays as it is."))

  defp may(_what, _left), do: Follow.refused(gettext("This parcel left already."))

  defp facts(:number, changeset, parcel) do
    with {:ok, name} <- courier(changeset, parcel) do
      number =
        changeset |> Changeset.get_attribute(:tracking_number) |> String.replace(~r/\s+/, "")

      after_it = %{parcel | carrier: Changeset.get_attribute(changeset, :carrier)}
      url = Changeset.get_attribute(changeset, :tracking_url) || Couriers.page(after_it, number)

      facts = %{
        tracking_number: number,
        carrier_name: name,
        tracking_url: url,
        label_wanted_at: nil
      }

      {:ok, Map.merge(facts, followed(after_it))}
    end
  end

  defp facts(:weight, changeset, parcel) do
    with {:ok, box} <- box(changeset, parcel),
         do: {:ok, if(box, do: %{box_name: box.name}, else: %{})}
  end

  defp facts(:wanted, _changeset, parcel) do
    case Couriers.wanted(parcel) do
      {:ok, _courier_and_service} ->
        {:ok, %{label_wanted_at: DateTime.utc_now(), label_trouble: nil}}

      {:error, sentence} ->
        Follow.refused(sentence)
    end
  end

  defp followed(%{state: :packed}), do: %{}

  defp followed(parcel) do
    now = DateTime.utc_now()
    %{quiet_from: Quiet.from(parcel.seen_at || now, parcel), look_at: Quiet.look_at(now, parcel)}
  end

  defp courier(changeset, %{site_id: site_id}) do
    named = changeset |> Changeset.get_attribute(:carrier_name) |> to_string() |> String.trim()

    case {Changeset.get_attribute(changeset, :carrier), named} do
      {nil, ""} -> Follow.refused(gettext("Say which courier takes it."), :carrier_name)
      {nil, name} -> {:ok, name}
      {key, _name} -> plugged(key, site_id)
    end
  end

  defp plugged(key, site_id) do
    case Couriers.fetch(key, site_id) do
      {:ok, plugin} -> {:ok, plugin.info().label}
      :error -> Follow.refused(gettext("This courier is not on in your store."), :carrier)
    end
  end

  defp box(changeset, %{site_id: site_id}) do
    if Changeset.changing_attribute?(changeset, :box_id),
      do: changeset |> Changeset.get_attribute(:box_id) |> Packed.box(site_id),
      else: {:ok, nil}
  end
end
