# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Told do
  @moduledoc """
  Tells the courier of a parcel that nobody knows where it is (`:ask_courier`), or what went wrong with it (`:report`), once each. A courier whose plugin takes such a message
  is told before the transaction. Any other a person has to call: the parcel keeps that they said so.
  """

  use Ash.Resource.Change

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Changes.Happens
  alias MishkaCommerce.Delivery.{Couriers, Follow}
  alias MishkaCommerce.Orders.Changes.Happened

  @kept %{ask_courier: {:traced_at, :asked}, report: {:reported_at, :reported}}

  @impl true
  def change(changeset, opts, %{actor: actor}) do
    {at, kind} = @kept[opts[:what]]

    changeset
    |> Changeset.before_transaction(&told(&1, opts[:what], at))
    |> Changeset.before_action(&kept(&1, opts[:what], at))
    |> Changeset.after_action(&written(&1, &2, kind, actor))
  end

  defp told(%{valid?: false} = changeset, _what, _at), do: changeset

  defp told(%{data: parcel} = changeset, what, at) do
    with :ok <- once(parcel, at),
         :ok <- Couriers.tell(parcel, message(what, Changeset.get_argument(changeset, :words))) do
      changeset
    else
      {:error, %{} = error} -> Changeset.add_error(changeset, error)
      {:error, sentence} -> Changeset.add_error(changeset, elem(Follow.refused(sentence), 1))
    end
  end

  defp message(:ask_courier, _words), do: :where_is_it
  defp message(:report, words), do: {:problem, words}

  defp once(parcel, at) do
    cond do
      Map.fetch!(parcel, at) != nil ->
        Follow.refused(gettext("The courier was told already."))

      parcel.state in [:packed, :opened] ->
        Follow.refused(gettext("This parcel did not leave yet."))

      true ->
        :ok
    end
  end

  defp kept(%{valid?: false} = changeset, _what, _at), do: changeset

  defp kept(changeset, what, at) do
    {_order, %{data: parcel} = changeset} = Happens.locked(changeset)

    case once(parcel, at) do
      :ok ->
        changeset
        |> Changeset.force_change_attribute(at, DateTime.utc_now())
        |> then(
          &if(what == :report,
            do:
              Changeset.force_change_attribute(&1, :reported, Changeset.get_argument(&1, :words)),
            else: &1
          )
        )

      {:error, error} ->
        Changeset.add_error(changeset, error)
    end
  end

  defp written(changeset, parcel, kind, actor) do
    words = Changeset.get_argument(changeset, :words)
    by = Happened.done_by(actor)

    about =
      Map.merge(by, %{kind: kind, at: DateTime.utc_now(), words: words, key: to_string(kind)})

    with {:ok, _event} <- Happens.wrote(parcel, about),
         :ok <- Happens.history(parcel, kind, by, words),
         do: {:ok, parcel}
  end
end
