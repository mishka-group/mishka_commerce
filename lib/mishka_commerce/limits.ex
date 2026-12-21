# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Limits do
  @moduledoc """
  The one module a cap asks (ADR 0017). On a server of one's own there is no plan and no cap, which is
  what it answers here: `cloud?/0` is false and `allowed?/2` always true. The limits of Mishka Cloud
  join with the Plan and usage page, behind the same functions, so a caller asks now and never
  changes:

      case Limits.allowed?(site_id, :product) do
        true -> create(product)
        false -> {:error, :limit_reached}
      end
  """

  @typedoc "What a plan may limit."
  @type meter :: :product | :store | :order

  @doc "Whether this install is on Mishka Cloud."
  @spec cloud?() :: boolean()
  def cloud?, do: false

  @doc "The key of the store's plan."
  @spec plan(String.t()) :: String.t()
  def plan(_site_id), do: "self_hosted"

  @doc "Whether the store may add one more `meter`."
  @spec allowed?(String.t(), meter()) :: boolean()
  def allowed?(_site_id, meter) when meter in [:product, :store, :order], do: true

  @doc "What the plan counts for the store, with its limits. A server of one's own counts nothing."
  @spec meters(String.t()) :: [map()]
  def meters(_site_id), do: []

  @doc "The plan the store moves to next, when one was chosen."
  @spec coming(String.t()) :: String.t() | nil
  def coming(_site_id), do: nil
end
