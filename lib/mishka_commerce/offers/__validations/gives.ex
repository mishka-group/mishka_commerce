# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Offers.Validations.Gives do
  @moduledoc """
  What a discount needs for its kind: a percent, an amount the currency allows, how many to buy and to get, or what a
  plugin's kind asks for (`MishkaCommerce.Offers.Kinds`). A limit is never set below the uses there are.

  What a plugin's kind keeps is checked as it was typed, before the save turns it into what the row holds.
  """

  use Ash.Resource.Validation
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Offers.Kinds

  @needed dgettext_noop("errors", "is required")

  @impl true
  def validate(%{tenant: site_id} = changeset, _opts, _context) when is_binary(site_id) do
    kind = Changeset.get_attribute(changeset, :kind)
    with :ok <- gives(kind, changeset, site_id), do: enough(changeset)
  end

  def validate(_changeset, _opts, _context),
    do: {:error, field: :site_id, message: @needed}

  defp gives("percent", changeset, _site_id), do: filled(changeset, [:percent])

  defp gives("amount", changeset, site_id) do
    with :ok <- filled(changeset, [:amount]) do
      most = changeset |> currency(site_id) |> Kinds.most()

      if beyond?(Changeset.get_attribute(changeset, :amount), most),
        do:
          {:error,
           field: :amount,
           message: dgettext_noop("errors", "is at most %{most}"),
           vars: [most: Amount.words(most)]},
        else: :ok
    end
  end

  defp gives("buy_x_get_y", changeset, _site_id), do: filled(changeset, [:buy_count, :get_count])
  defp gives("free_delivery", _changeset, _site_id), do: :ok
  defp gives(nil, _changeset, _site_id), do: {:error, field: :kind, message: @needed}

  defp gives(kind, changeset, site_id) do
    case Kinds.cast(kind, Changeset.get_attribute(changeset, :data), site_id) do
      {:ok, _kept} -> :ok
      {:error, message} -> {:error, field: :data, message: message}
    end
  end

  defp beyond?(%{currency: own} = amount, %{currency: currency} = most),
    do: own == currency and Amount.compare(amount, most) == :gt

  defp filled(changeset, fields) do
    case Enum.find(fields, &is_nil(Changeset.get_attribute(changeset, &1))) do
      nil -> :ok
      field -> {:error, field: field, message: @needed}
    end
  end

  defp currency(%{data: %{currency: currency}}, _site_id) when is_binary(currency), do: currency

  defp currency(_new, site_id),
    do: MishkaCommerce.public_store_profile!(tenant: site_id, authorize?: false).currency

  defp enough(%{action_type: :update, data: %{uses_count: used}} = changeset) do
    case Changeset.get_attribute(changeset, :limit_total) do
      limit when is_integer(limit) and limit > 0 and limit < used ->
        {:error,
         field: :limit_total,
         message: dgettext_noop("errors", "is below the uses there are already (%{used})"),
         vars: [used: used]}

      _enough ->
        :ok
    end
  end

  defp enough(_new), do: :ok
end
