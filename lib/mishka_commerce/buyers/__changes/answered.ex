# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.Answered do
  @moduledoc """
  Writes a yes with its proof (`yes: :staff | :account | :given`), or takes one back (`no: :staff | :account |
  :link`), and both into the customer's history.

  `:given` keeps the source and the words the caller gave. A yes the staff wrote down has our own words for
  what it was, since the customer was shown none.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Buyers.Changes.Happened
  alias MishkaCommerce.Buyers.Helpers

  @said_so "Said yes to the store's staff, who wrote it down."

  @impl true
  def change(changeset, opts, context) do
    changeset
    |> answered(opts[:yes], opts[:no])
    |> Changeset.after_action(fn changeset, consent ->
      kind = if consent.agreed, do: :agreed, else: :withdrew
      about = %{"consent" => to_string(consent.kind), "source" => source(consent)}

      with {:ok, _line} <-
             Happened.write(consent, kind, about, Happened.staff(changeset, context)) do
        Helpers.count(:consent, consent.site_id, %{kind: consent.kind, agreed: consent.agreed})
        {:ok, consent}
      end
    end)
  end

  defp source(%{agreed: true, source: source}), do: to_string(source)
  defp source(%{withdrawn_source: source}), do: to_string(source)

  defp answered(changeset, nil, source) do
    changeset
    |> Changeset.force_change_attribute(:agreed, false)
    |> Changeset.force_change_attribute(:withdrawn_at, DateTime.utc_now())
    |> Changeset.force_change_attribute(:withdrawn_source, source)
  end

  defp answered(changeset, yes, _no) do
    changeset
    |> Changeset.force_change_attribute(:agreed, true)
    |> Changeset.force_change_attribute(:at, DateTime.utc_now())
    |> Changeset.force_change_attribute(:withdrawn_at, nil)
    |> Changeset.force_change_attribute(:withdrawn_source, nil)
    |> proof(yes)
  end

  defp proof(changeset, :given), do: changeset

  defp proof(changeset, :account),
    do: Changeset.force_change_attribute(changeset, :source, :account)

  defp proof(changeset, :staff) do
    changeset
    |> Changeset.force_change_attribute(:source, :staff)
    |> Changeset.force_change_attribute(:text_shown, @said_so)
  end
end
