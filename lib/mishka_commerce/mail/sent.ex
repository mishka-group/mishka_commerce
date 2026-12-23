# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Sent do
  @moduledoc """
  How many emails a store sent in the last 30 days, in one query for the whole page. Emails of test orders and those a person sent to
  themself are not counted, and neither is what went another way than by email.

  The core's mailer does not hear whether an email was opened, so `opened` counts only for a store whose provider has a plugin that tells
  (`MishkaCommerce.Mail.heard/3`): `opens?` says whether one ever did.
  """

  require Ash.Query

  alias MishkaCommerce.Mail.{Kind, Letter}

  @days 30
  @most 80
  @names for place <- 1..@most, do: {:"sent_#{place}", :"opened_#{place}"}

  @type numbers :: %{
          of: %{String.t() => %{sent: non_neg_integer(), opened: non_neg_integer()}},
          sent: non_neg_integer(),
          opened: non_neg_integer(),
          missed: non_neg_integer(),
          opens?: boolean(),
          most: {Kind.t(), float()} | nil
        }

  @doc "The numbers of the emails `kinds` of the store."
  @spec numbers([Kind.t()], String.t()) :: numbers()
  def numbers(kinds, site_id) do
    named = Enum.zip(kinds, @names)

    found =
      site_id
      |> letters()
      |> Ash.aggregate!([missed() | Enum.flat_map(named, &counts/1)],
        tenant: site_id,
        authorize?: false
      )

    of =
      Map.new(named, fn {%{key: key}, {sent, opened}} ->
        {key, %{sent: found[sent], opened: found[opened]}}
      end)

    all = Map.values(of)
    opened = Enum.sum_by(all, & &1.opened)

    %{
      of: of,
      sent: Enum.sum_by(all, & &1.sent),
      opened: opened,
      missed: found.missed,
      opens?: opened > 0,
      most: most(kinds, of)
    }
  end

  defp letters(_site_id) do
    Ash.Query.filter(
      Letter,
      channel == "email" and not test and not trial and inserted_at > ago(@days, :day)
    )
  end

  defp missed,
    do: {:missed, :count, query: Ash.Query.filter(Letter, state in [:failed, :bounced])}

  defp counts({%{key: key}, {sent, opened}}) do
    gone = Ash.Query.filter(Letter, email == ^key and state in [:sent, :bounced])

    [
      {sent, :count, query: gone},
      {opened, :count, query: Ash.Query.filter(gone, not is_nil(opened_at))}
    ]
  end

  defp most(kinds, of) do
    kinds
    |> Enum.map(&{&1, share(of[&1.key])})
    |> Enum.filter(fn {_kind, share} -> share not in [nil, 0.0] end)
    |> Enum.max_by(&elem(&1, 1), fn -> nil end)
  end

  @doc "How much of what was sent was opened, from 0 to 1; nil when nothing was sent."
  @spec share(map() | nil) :: float() | nil
  def share(%{sent: sent, opened: opened}) when sent > 0, do: opened / sent
  def share(_nothing), do: nil
end
