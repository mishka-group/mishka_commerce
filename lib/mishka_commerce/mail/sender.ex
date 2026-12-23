# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Sender do
  @moduledoc """
  Who the emails of a store come from: what the core's mailer has for the site, and who may change it.

  Until somebody wrote a name, it is the store's, as its emails say it. The core's own answer is the title of the installation where the
  site has none, and a buyer does not know that one.
  """

  alias MishkaCmsCore.Mail, as: Mailer
  alias MishkaCmsCore.Settings
  alias MishkaCommerceWeb.Shared.StoreName

  @keys [name: "mailer.from_name", address: "mailer.from", reply: "mailer.reply_to"]

  @type t :: %{name: String.t(), address: String.t(), reply: String.t()}

  @doc "What stands on an email of the store."
  @spec of(String.t()) :: t()
  def of(site_id) do
    address = Mailer.from_address(site_id)

    %{
      name: name(own(site_id).name, site_id),
      address: address,
      reply: Mailer.reply_to(site_id) || address
    }
  end

  defp name("", site_id), do: site_id |> StoreName.of() |> String.replace(~r/[\r\n]+/, " ")
  defp name(_own, site_id), do: Mailer.from_name(site_id)

  @doc "What the store set by itself, empty where the core's own stands."
  @spec own(String.t()) :: t()
  def own(site_id),
    do: Map.new(@keys, fn {field, key} -> {field, Settings.get_own(key, "", site_id) || ""} end)

  @doc "Whether `actor` may change it."
  @spec allowed?(map() | nil) :: boolean()
  def allowed?(actor) do
    Enum.all?(@keys, fn {_field, key} ->
      Settings.permitted?(%{permission: Settings.write_permission(key)}, actor)
    end)
  end

  @doc "Writes it as `actor`. The first value the mailer refuses ends it."
  @spec put(map(), String.t(), t()) :: :ok | {:error, term()}
  def put(actor, site_id, sender) do
    Enum.reduce_while(@keys, :ok, fn {field, key}, :ok ->
      case Settings.put_as(actor, key, sender[field], site_id: site_id, category: "email") do
        {:ok, _saved} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end
end
