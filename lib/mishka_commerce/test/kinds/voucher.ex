# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Kinds.Voucher do
  @moduledoc """
  A product kind for tests: a voucher that hands out a code a unit, with no parcel and no stock. It is a
  whole `MishkaCommerce.Plugin.ProductKind`, to copy from, but for where it keeps its codes: in the
  memory of the run, by the line's id.
  """

  use MishkaCommerce.Plugin.ProductKind,
    key: "voucher",
    label: "Voucher",
    summary: "Hands out a code for each unit once it is paid."

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Plugin.ProductKind.Part

  defmodule Fields do
    @moduledoc "What a voucher keeps for its product: how long a code works, and the most in one go."

    use GuardedStruct

    guardedstruct do
      field :valid_months, integer(),
        default: 12,
        derives: "validate(integer, min_len=1, max_len=60)"

      field :most_at_once, integer(),
        default: 10,
        derives: "validate(integer, min_len=1, max_len=100)"
    end
  end

  @impl true
  def editor_section(:product), do: Fields
  def editor_section(:variant), do: nil

  @impl true
  def needs_delivery?(_sold), do: false

  @impl true
  def tracks_stock?(_sold), do: false

  @impl true
  def can_sell(%{product_data: data}, quantity) do
    if quantity <= Map.get(data, "most_at_once", 10),
      do: :ok,
      else: {:refuse, gettext("That is more vouchers than one order can have.")}
  end

  @impl true
  def fulfil(line, buyer) do
    %{ref: ref} = keep(line.id, &(&1 || made(line, buyer)))
    {:ok, ref}
  end

  defp made(line, buyer) do
    codes = Enum.map(1..line.quantity, &code(line.id, &1))

    %{ref: "voucher-" <> line.id, codes: codes, taken: 0, email: buyer.email, site: line.site_id}
  end

  # The same line has the same codes, whoever asks and when.
  defp code(id, unit) do
    <<code::binary-size(10), _rest::binary>> =
      :sha256 |> :crypto.hash("#{id}:#{unit}") |> Base.encode32()

    code
  end

  @impl true
  def revoke(line, units, _why), do: taken(line, &max(&1, min(units, line.quantity)))

  @impl true
  def restore(line, units), do: taken(line, &min(&1, line.quantity - units))

  defp taken(line, count) do
    keep(line.id, &(&1 && %{&1 | taken: count.(&1.taken)}))
    :ok
  end

  @impl true
  def buyer_parts(line, _buyer) do
    for code <- line.id |> kept() |> usable() do
      %Part{type: :code, label: gettext("Voucher code"), value: code}
    end
  end

  defp usable(nil), do: []
  defp usable(%{codes: codes, taken: taken}), do: Enum.drop(codes, taken)

  @impl true
  def line_state(line) do
    held = kept(line.id)

    case {held, usable(held)} do
      {nil, _none} ->
        %{state: :waiting, detail: nil}

      {_held, []} ->
        %{state: :revoked, detail: nil}

      {_held, codes} ->
        %{
          state: :done,
          detail:
            gettext(
              ".input {$count :number}\n.match $count\none {{{$count} code}}\n* {{{$count} codes}}",
              count: length(codes)
            )
        }
    end
  end

  @impl true
  def erase(buyer, site_id) do
    Agent.update(memory(), fn lines ->
      Map.new(lines, fn
        {id, %{email: email, site: ^site_id} = held} when email == buyer.email ->
          {id, %{held | email: nil}}

        other ->
          other
      end)
    end)
  end

  @impl true
  def export(buyer, site_id) do
    lines = Agent.get(memory(), & &1)

    {:ok,
     for {_id, %{email: email, site: ^site_id, codes: codes}} <- lines, email == buyer.email do
       %{codes: codes}
     end}
  end

  @impl true
  def numbers(site_id, _days) do
    held = memory() |> Agent.get(&Map.values/1) |> Enum.filter(&(&1.site == site_id))
    %{"codes" => Enum.sum_by(held, &length(usable(&1)))}
  end

  defp kept(id), do: Agent.get(memory(), & &1[id])

  defp keep(id, change) do
    Agent.get_and_update(memory(), fn lines ->
      held = change.(lines[id])
      {held, Map.put(lines, id, held)}
    end)
  end

  defp memory do
    case Agent.start(fn -> %{} end, name: __MODULE__) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
    end
  end
end
