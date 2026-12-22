# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.MoveConsents do
  @moduledoc """
  Of the answers two merged customers gave about the same kind of news, the newest one counts, a yes or a no
  (`MishkaCommerce.Buyers.Merge`). The older one is dropped, so nothing is sent on it.
  """

  use Ash.Resource.Actions.Implementation

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Consent

  @impl true
  def run(
        %{arguments: %{signal: %{from_id: from_id, to_id: to_id}}, tenant: site_id},
        _opts,
        _context
      ) do
    opts = [tenant: site_id, authorize?: false]
    held = Map.new(of(to_id, opts), &{&1.kind, &1})
    from_id |> of(opts) |> Enum.each(&settle(&1, held[&1.kind], to_id, opts))
  end

  defp of(customer_id, opts) do
    Consent
    |> Ash.Query.for_read(:system_of_customer, %{customer_id: customer_id}, opts)
    |> Ash.read!()
  end

  defp settle(answer, nil, to_id, opts), do: move(answer, to_id, opts)

  defp settle(answer, held, to_id, opts) do
    case DateTime.compare(said(answer), said(held)) do
      :gt ->
        drop(held, opts)
        move(answer, to_id, opts)

      _older ->
        drop(answer, opts)
    end
  end

  defp said(%{withdrawn_at: %DateTime{} = at}), do: at
  defp said(%{at: at}), do: at

  defp move(answer, to_id, opts),
    do: answer |> Changeset.for_update(:system_move, %{customer_id: to_id}, opts) |> Ash.update!()

  defp drop(answer, opts),
    do: answer |> Changeset.for_destroy(:system_drop, %{}, opts) |> Ash.destroy!()
end
