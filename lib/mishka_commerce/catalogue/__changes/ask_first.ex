# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.AskFirst do
  @moduledoc """
  Asks the store's plugins before a product goes live or is deleted: `question:` names the event of
  `MishkaCommerce.Events`, and its payload is `%{product: product}`. A refusal, and a plugin that fails,
  stops it with the plugin's sentence.

  It asks before the transaction opens, since a plugin has a connection of its own
  (`MishkaCommerce.PluginRun`). With `check: :sellable` a product that lacks something is refused first,
  and nobody is asked.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.Catalogue.Sellable
  alias MishkaCommerce.{Events, PluginRun}

  @impl true
  def init(opts) do
    case opts[:question] in [:product_before_publish, :product_before_delete] do
      true -> {:ok, opts}
      false -> {:error, "AskFirst needs the :question to ask"}
    end
  end

  @impl true
  def change(changeset, opts, _context) do
    Changeset.before_transaction(changeset, fn %{data: product} = changeset ->
      case missing(product, opts[:check]) do
        [] -> asked(changeset, product, opts[:question])
        missing -> Changeset.add_error(changeset, missing)
      end
    end)
  end

  defp missing(product, :sellable), do: Sellable.missing(product)
  defp missing(_product, nil), do: []

  defp asked(changeset, product, question) do
    case PluginRun.ask(event(question), %{product: product}, product.site_id) do
      {:ok, _payload} ->
        changeset

      {:refuse, sentence} ->
        error = InvalidChanges.exception(fields: [:status], message: sentence)
        Changeset.add_error(changeset, error)
    end
  end

  defp event(:product_before_publish), do: Events.product_before_publish()
  defp event(:product_before_delete), do: Events.product_before_delete()
end
