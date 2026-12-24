# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Actions.FromParcelForm do
  @moduledoc """
  What the forms of parcels do, as the person who sent them, in the store of the order: `:pack` (`MishkaCommerce.Delivery.PackForm`), `:track`
  (`MishkaCommerce.Delivery.NumberForm`) and `:give` (`MishkaCommerce.Delivery.FetchForm`). A refusal of the parcel is said on the field it is about.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Delivery.Shipment
  alias MishkaCommerce.Helpers.Reader

  @fields %{
    pack: %{pieces: :units, box_id: :box, weight_grams: :weight_grams, field: :units},
    track: %{
      tracking_number: :tracking_number,
      tracking_url: :tracking_url,
      carrier: :carrier,
      carrier_name: :carrier_name,
      field: :tracking_number
    },
    give: %{code: :code, field: :code}
  }

  @impl true
  def create(changeset, opts, %{actor: actor}) do
    form = struct(changeset.resource, Map.put(changeset.attributes, :id, Ash.UUID.generate()))
    does = opts[:does]

    case does |> asked(form, Reader.acting(actor, form.store)) |> done() do
      {:ok, parcel} -> {:ok, %{form | parcel_id: parcel.id}}
      {:error, error} -> {:error, wrong(error, @fields[does])}
    end
  end

  defp asked(:pack, form, scope) do
    pieces =
      for {id, units} <- form.units || %{},
          is_integer(units) and units > 0,
          do: %{line_id: id, quantity: units}

    if pieces == [] do
      {:refuse, gettext("Put at least one piece in the parcel.")}
    else
      facts = %{order_id: form.about, pieces: pieces, box_id: blank(form.box)}

      facts =
        if form.weight_grams, do: Map.put(facts, :weight_grams, form.weight_grams), else: facts

      Ash.Changeset.for_create(Shipment, :pack, facts, scope)
    end
  end

  defp asked(:track, form, scope) do
    facts = Map.take(form, [:tracking_number, :carrier, :carrier_name, :tracking_url])
    change(form, :track, Map.new(facts, fn {name, value} -> {name, blank(value)} end), scope)
  end

  defp asked(:give, form, scope),
    do: change(form, :give, %{code: form.code, without_code: form.known == true}, scope)

  defp change(%{about: id}, action, facts, scope) do
    with {:ok, parcel} <- MishkaCommerce.get_parcel(id, scope),
         do: Ash.Changeset.for_update(parcel, action, facts, scope)
  end

  defp done(%Ash.Changeset{action_type: :create} = changeset), do: Ash.create(changeset)
  defp done(%Ash.Changeset{} = changeset), do: Ash.update(changeset)
  defp done(refused), do: refused

  defp blank(""), do: nil
  defp blank(value), do: value

  defp wrong({:refuse, sentence}, %{field: field}),
    do: InvalidAttribute.exception(field: field, message: sentence)

  defp wrong(%{errors: errors}, fields) do
    for error <- errors do
      asked = Map.get(error, :field) || error |> Map.get(:fields) |> List.wrap() |> List.first()

      InvalidAttribute.exception(
        field: Map.get(fields, asked, fields.field),
        message: said(error),
        vars: Map.get(error, :vars, [])
      )
    end
  end

  defp said(%{message: "" <> sentence}), do: sentence
  defp said(error), do: MishkaCommerceWeb.Shared.Refusal.sentence(error)
end
