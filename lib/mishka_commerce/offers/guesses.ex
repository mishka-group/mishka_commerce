# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Guesses do
  @moduledoc """
  How many wrong codes somebody may type, so nobody finds a code by trying them all.

  A try is counted before the code is looked up, in one step, and given back when the code was right. So many tries at
  once are counted as many, and only wrong ones count. In ten minutes the most are:

    * 10 of one visitor, by the text the caller gives for them (the session's key);
    * 10 of one account, for the buyer who is signed in, whatever cookie they come with;
    * 100 of one network, for everybody else: an IPv4 address and the 255 beside it, or an IPv6 /64. An office or
      a phone network shares one, so it is wide. An address that is not of the open internet names a proxy and not
      a buyer, and is not counted.

  **None of them is a count that strangers fill for others.** All wrong tries of a store are counted too, but that
  count refuses nobody: once in ten minutes, as it reaches 200, it tells the store's sellers
  (`waiting/1`).

  The limits slow a guesser down; what keeps a code is the code. One the system made has ten characters of 31, which is
  49 bits (`MishkaCommerce.Offers.Codes`). One a seller typed, such as SUMMER10, is public.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Notify
  alias MishkaCmsCore.Notify.Notification
  alias MishkaCmsCore.Runtime.States.RateLimitState
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Helpers.TimeZones
  alias MishkaCommerce.Offers.Helpers

  @window :timer.minutes(10)
  @tries 10
  @network 100
  @many 200
  @told "commerce:discount:guessed"
  @page "/admin/dashboard/commerce/discounts"
  @permission "admin:dashboard:commerce:discount"

  @typedoc "One limit a try counts for: its key, how many it allows, and whose it is."
  @type limit :: {String.t(), pos_integer(), :visitor | :account | :network}

  @typedoc """
  Who types: the visitor's own text, the account when the signed-in person of this session is the customer, and the
  client's address as the CMS reads it (`client_request.remote_ip`), nil while there is none.
  """
  @type who :: %{
          visitor: String.t() | :staff,
          account: String.t() | nil,
          address: String.t() | nil
        }

  @doc "The limits a try of this person counts for. The seller's own pages (`:staff`) have none."
  @spec limits(String.t(), who()) :: [limit()]
  def limits(_site_id, %{visitor: :staff}), do: []

  def limits(site_id, %{visitor: visitor, account: account, address: address})
      when is_binary(visitor) do
    mine = {key("visitor", site_id, visitor), @tries, :visitor}

    case {account, network(address)} do
      {id, _any} when is_binary(id) -> [mine, {key("account", site_id, id), @tries, :account}]
      {nil, nil} -> [mine]
      {nil, network} -> [mine, {key("network", site_id, network), @network, :network}]
    end
  end

  # Nothing of a person is kept as it is, only what it hashes to.
  defp key(whose, site_id, of),
    do: "commerce_code_#{whose}:#{site_id}:" <> Base.encode16(:crypto.hash(:sha256, of))

  defp network(address) when is_binary(address) do
    case address |> String.to_charlist() |> :inet.parse_strict_address() do
      {:ok, address} -> part(address)
      {:error, _no_address} -> nil
    end
  end

  defp network(nil), do: nil

  defp part({0, 0, 0, 0, 0, 0xFFFF, _, _} = mapped),
    do: mapped |> :inet.ipv4_mapped_ipv6_address() |> part()

  defp part({a, b, _, _})
       when a in [0, 10, 127] or {a, b} == {192, 168} or {a, b} == {169, 254} or
              (a == 172 and b in 16..31) or (a == 100 and b in 64..127),
       do: nil

  defp part({a, b, c, _}), do: "#{a}.#{b}.#{c}"
  defp part({a, b, c, d, _, _, _, _}) when a in 0x2000..0x3FFF, do: "#{a}:#{b}:#{c}:#{d}"
  defp part(_ipv6_of_no_open_net), do: nil

  @doc "Counts a try. Who had too many before it is named, and the try is given back to the others."
  @spec count([limit()]) :: :ok | {:too_many, :visitor | :account | :network}
  def count(limits), do: count(limits, [])

  defp count([], _done), do: :ok

  defp count([{key, most, whose} = limit | others], done) do
    case RateLimitState.hit(key, @window, most) do
      {:allow, _count} ->
        count(others, [limit | done])

      {:deny, _wait} ->
        give_back(done)
        {:too_many, whose}
    end
  end

  @doc "Gives a try back: the code was right."
  @spec give_back([limit()]) :: :ok
  def give_back(limits),
    do: Enum.each(limits, fn {key, _most, _whose} -> RateLimitState.inc(key, @window, -1) end)

  @doc "Watches a wrong try of the store. The one that makes it many tells the sellers, and none is refused for it."
  @spec watch(String.t()) :: :ok
  def watch(site_id) do
    if RateLimitState.inc("commerce_codes:#{site_id}", @window, 1) == @many, do: tell(site_id)
    :ok
  end

  defp tell(site_id) do
    Helpers.count(:many_tries, site_id)

    told =
      Notify.deliver(
        %{
          type: @told,
          title: gettext_noop("Someone is trying many discount codes"),
          body:
            gettext_noop(
              "Buyers can still use theirs. A code that is easy to guess may be found: pause it, or make single codes instead."
            ),
          severity: :warn,
          link: @page,
          source: "mishka_commerce"
        },
        tenant_permissions: @permission,
        master_permissions: @permission,
        site_id: site_id,
        dedup_key: "#{@told}:#{site_id}"
      )

    with {:error, error} <- told,
         do: Failure.log("the sellers were not told of many tries", :error, error, [])
  end

  @doc """
  When this person was last told that many codes are tried, on the clock of the store it was in, while they have not read
  it: a line of "Needs you".
  """
  @spec waiting(map()) :: DateTime.t() | nil
  def waiting(%{id: _id} = user) do
    Notification
    |> Ash.Query.for_read(:feed, %{}, actor: user, tenant: user.site_id)
    |> Ash.Query.filter(type == ^@told and is_nil(read_at))
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.read_one!()
    |> case do
      nil -> nil
      %{inserted_at: at, site_id: site_id} -> TimeZones.at(at, site_id)
    end
  end
end
