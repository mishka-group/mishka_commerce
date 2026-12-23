# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Changes.MakeCodes do
  @moduledoc """
  Makes many codes of a discount at once, each for one order. The first time the prefix is given; more start the same
  way. The row of the discount is locked first, so two people who press at once never pass the most one can carry.

  The first 500 are there as it is saved. The others wait for a job (`MishkaCommerce.Offers.MoreCodes`), which tells who asked.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Offers.{Codes, Discount, Helpers, MoreCodes}

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset |> Changeset.before_action(&ready/1) |> Changeset.after_action(&made(&1, &2, actor))
  end

  defp ready(%{data: %{id: id}, tenant: site_id} = changeset) do
    %{batch: batch, batch_count: had, codes_waiting: waiting} = locked(id, site_id)
    prefix = batch || changeset |> Changeset.get_argument(:prefix) |> Codes.read()
    more = Changeset.get_argument(changeset, :count)

    cond do
      had + waiting + more > Codes.most() ->
        Codes.wrong(changeset, :count, most())

      is_nil(prefix) or not (prefix =~ ~r/\A[A-Z0-9]{2,10}\z/) ->
        Codes.wrong(changeset, :prefix, letters())

      is_nil(batch) and Codes.prefix_taken?(prefix, id, site_id) ->
        Codes.wrong(changeset, :prefix, another())

      true ->
        Changeset.set_context(changeset, %{prefix: prefix})
    end
  end

  defp most,
    do:
      dgettext_noop(
        "errors",
        "is more than the 5,000 one discount can carry. Duplicate it for more"
      )

  defp letters, do: dgettext_noop("errors", "is 2 to 10 letters and digits, with no spaces")
  defp another, do: dgettext_noop("errors", "is the prefix of another discount's codes")

  defp locked(id, site_id) do
    {:ok, %{}} = MishkaCommerce.system_lock_discount(id, tenant: site_id, authorize?: false)
    Ash.get!(Discount, id, load: [:batch, :batch_count], tenant: site_id, authorize?: false)
  end

  defp made(%{context: %{prefix: prefix}} = changeset, discount, actor) do
    asked = Changeset.get_argument(changeset, :count)
    count = min(asked, Codes.at_once())

    with :ok <- prefix |> Codes.made(count) |> Codes.write(discount, %{batch: prefix, limit: 1}) do
      Helpers.count(:codes, discount.site_id, %{}, count)
      the_rest(discount, asked - count, actor)
    end
  end

  defp the_rest(discount, 0, _actor), do: {:ok, discount}

  defp the_rest(%{site_id: site_id} = discount, count, actor) do
    with {:ok, waits} <- MoreCodes.wait(discount, count) do
      asked_by = %{asked_by: actor && actor.id}
      AshOban.run_trigger(waits, :make_rest, tenant: site_id, action_arguments: asked_by)
      {:ok, waits}
    end
  end
end
