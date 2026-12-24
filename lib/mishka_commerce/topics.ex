# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Topics do
  @moduledoc """
  Every PubSub topic of Commerce, named once, on `MishkaCmsCore.PubSub`. No page spells a topic.

  There are ten areas (`areas/0`), each with two topics: `commerce:<site_id>:<area>` for the pages of
  one store and `commerce:all:<area>` for a master on All stores. The message is

      {:commerce, area, moment, %{id: id, site_id: site_id}}

  with ids only, so no personal data and no secret is ever broadcast: a page reads the row again with
  its own actor.

  The moment is `:created`, `:changed` or `:deleted`, and `:switched` for a plugin a store turned on or off. A page needs no
  more, as it reads the row again; what happened in the shop's own words is a notice (`MishkaCommerce.Events.notices/0`).

  | Area | Rows |
  |---|---|
  | `orders` | the orders |
  | `products` | the products, their variants and collections |
  | `stock` | the levels, the batches and the places |
  | `carts` | the carts |
  | `returns` | the returns |
  | `payments` | the payments, the providers, the tax and the payouts |
  | `plugins` | the switches of the plugins, by their key |
  | `customers` | the customers and what they have |
  | `store` | the store's profile, its settings and currencies |
  | `deliveries` | what a webhook sent |

  ## From a resource

  A resource names this module in its `pub_sub`, and one publication does both jobs: a topic of
  mishka_gervaz's own (`commerce:<thing>:...`, which a table's `realtime` listens on) goes to the CMS's
  endpoint as it is, and `area` publishes to the two topics above:

      pub_sub do
        module MishkaCommerce.Topics
        prefix "commerce"

        publish_all :update, ["store_profile", [nil, :site_id], "updated"]
        publish_all :update, ["area", "store", "changed"]
      end

  Either way only the id and the store of the row go out (`broadcast/3`), whatever the row, its metadata or its changeset hold: a
  secret shown once is in the metadata, and no publication has to remember that.
  """

  alias Ash.Notifier.Notification
  alias MishkaCommerce.Areas
  alias MishkaCommerce.Buyers.Helpers

  @pubsub MishkaCmsCore.PubSub
  @endpoint Application.compile_env!(:mishka_cms_core, :endpoint)
  # The host's endpoint, which this package on its own does not have outside its tests.
  @compile {:no_warn_undefined, @endpoint}
  @areas ~w(orders products stock carts returns payments plugins customers store deliveries)
  @area "commerce:area:"

  # The moments a resource may publish, so a topic never makes an atom.
  @moments %{"created" => :created, "changed" => :changed, "deleted" => :deleted}

  @typedoc "What a page hears."
  @type message :: {:commerce, String.t(), atom(), %{id: term(), site_id: String.t() | nil}}

  @doc "Every topic area: the ten of the plan, and what an area adds (`c:MishkaCommerce.Area.topics/0`)."
  @spec areas() :: [String.t()]
  def areas, do: @areas ++ Areas.topics()

  @doc "The topic of `area` for one store, or for every store with `nil`."
  @spec topic(String.t(), String.t() | nil) :: String.t()
  def topic(area, nil), do: "commerce:all:" <> area
  def topic(area, site_id), do: "commerce:#{site_id}:#{area}"

  @doc "Subscribes the caller to `areas` of one store, or of every store with `nil`."
  @spec subscribe(String.t() | [String.t()], String.t() | nil) :: :ok
  def subscribe(areas, site_id) do
    areas
    |> List.wrap()
    |> Enum.each(&(:ok = Phoenix.PubSub.subscribe(@pubsub, topic(&1, site_id))))
  end

  @doc """
  Tells the pages of the store, and a master's on All stores, that `id` of `area` had `moment`. A row of no
  store, such as a view kept on All stores, is told to those alone.
  """
  @spec tell(String.t(), atom(), term(), String.t() | nil) :: :ok
  def tell(area, moment, id, site_id)
      when is_atom(moment) and (is_binary(site_id) or is_nil(site_id)) do
    message = {:commerce, area, moment, %{id: id, site_id: site_id}}

    [site_id, nil]
    |> Enum.uniq()
    |> Enum.each(&Phoenix.PubSub.broadcast(@pubsub, topic(area, &1), message))
  end

  @doc """
  What `Ash.Notifier.PubSub` calls for a resource that names this module. A row is told by its id and its store alone
  (`MishkaCommerce.Buyers.Helpers.only_ids/1`): a table reads it again as its own reader.
  """
  @spec broadcast(String.t(), String.t(), term()) :: :ok | {:error, term()}
  def broadcast(@area <> rest, _event, %Notification{
        data: %{id: id, site_id: site_id}
      }) do
    [area, moment] = String.split(rest, ":")
    tell(area, Map.fetch!(@moments, moment), id, site_id)
  end

  def broadcast(topic, event, %Notification{} = heard),
    do: @endpoint.broadcast(topic, event, Helpers.only_ids(heard))

  def broadcast(topic, event, message), do: @endpoint.broadcast(topic, event, message)
end
