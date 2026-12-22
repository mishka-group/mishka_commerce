# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.MoreCodes do
  @moduledoc """
  The codes a discount still waits for, when more were asked for than one save writes (`MishkaCommerce.Offers.Codes.at_once/0`).
  The discount keeps how many in `codes_waiting`, and the job `:make_rest` of `MishkaCommerce.Offers.Discount` writes them.

  Each batch is a transaction of its own, so an order that uses the discount waits for one batch at most and never for all
  of them. One that is deleted meanwhile, or whose codes are, stops after the batch it is in.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCmsCore.Notify
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Offers.{Codes, Discount, Helpers}

  @ready "commerce:discount:codes_ready"
  @page "/admin/dashboard/commerce/discounts"
  @permission "admin:dashboard:commerce:discount"

  @doc "Writes all that wait, batch by batch, and tells the person `asked_by` (or, with nobody named, the sellers) when the last is there."
  @spec make(struct(), String.t() | nil) :: :ok | {:error, term()}
  def make(%{id: id, site_id: site_id} = discount, asked_by) do
    case Ash.transact(Discount, fn -> batch(id, site_id) end) do
      {:ok, :nothing_waits} ->
        :ok

      {:ok, {count, left}} ->
        Helpers.count(:codes, site_id, %{}, count)
        if left > 0, do: make(discount, asked_by), else: tell(discount, asked_by)

      {:error, error} ->
        {:error, error}
    end
  end

  @doc "Has the discount wait for `count` codes more, or for fewer. Whoever calls holds its row."
  @spec wait(struct(), integer()) :: {:ok, struct()} | {:error, term()}
  def wait(discount, 0), do: {:ok, discount}

  def wait(%{site_id: site_id} = discount, count) do
    discount
    |> Changeset.for_update(:system_wait, %{by: count}, tenant: site_id, authorize?: false)
    |> Ash.update()
  end

  defp batch(id, site_id) do
    case MishkaCommerce.system_lock_discount(id, tenant: site_id, authorize?: false) do
      {:ok, %{removed_at: nil, codes_waiting: waiting} = discount} when waiting > 0 ->
        write(discount, min(waiting, Codes.at_once()))

      {:ok, _deleted_or_done} ->
        :nothing_waits
    end
  end

  defp write(%{site_id: site_id} = discount, count) do
    opts = [tenant: site_id, authorize?: false]
    %{batch: prefix} = Ash.load!(discount, :batch, opts)

    with :ok <- prefix |> Codes.made(count) |> Codes.write(discount, %{batch: prefix, limit: 1}),
         {:ok, %{codes_waiting: left}} <- wait(discount, -count),
         do: {count, left}
  end

  defp tell(%{id: id, site_id: site_id}, asked_by) do
    told =
      Notify.deliver(
        %{
          type: @ready,
          title: gettext_noop("Your single codes are ready"),
          body: gettext_noop("All of them work now, and the page of the discount has the file."),
          severity: :success,
          link: "#{@page}/#{id}",
          source: "mishka_commerce"
        },
        [site_id: site_id] ++ whom(asked_by)
      )

    with {:error, error} <- told,
         do: Failure.log("nobody was told that the single codes are ready", :error, error, [])

    :ok
  end

  defp whom(nil), do: [tenant_permissions: @permission, master_permissions: @permission]
  defp whom(asked_by), do: [user: asked_by]
end
