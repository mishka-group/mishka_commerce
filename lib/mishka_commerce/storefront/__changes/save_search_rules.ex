# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Changes.SaveSearchRules do
  @moduledoc """
  Writes the settings of `MishkaCommerce.Storefront.SearchRules`, all or none. A wrong line of words is refused with its number.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Helpers.FormStore
  alias MishkaCommerce.Settings
  alias MishkaCommerce.Storefront.Terms

  @keys [
    looks: "commerce.storefront.search_in",
    filters: "commerce.storefront.filters",
    same: "commerce.storefront.same_words"
  ]

  @doc "What the store has now, by the fields of the form."
  @spec now(String.t()) :: %{looks: [String.t()], filters: [String.t()], same: String.t()}
  def now(site_id), do: Map.new(@keys, fn {field, key} -> {field, Settings.get(key, site_id)} end)

  @doc "Puts `values` back, as `actor`."
  @spec put(map(), String.t(), map()) :: :ok | {:error, term()}
  def put(actor, site_id, values) do
    Enum.reduce_while(@keys, :ok, fn {field, key}, :ok ->
      case Settings.put(actor, key, values[field], site_id) do
        {:ok, _saved} -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  @impl true
  def create(changeset, _opts, %{actor: actor}) when is_map(actor) do
    {:ok, asked} = Ash.Changeset.apply_attributes(changeset)
    values = %{looks: asked.looks, filters: asked.filters, same: asked.same || ""}

    with {:ok, site_id} when is_binary(site_id) <- FormStore.of(changeset.tenant, actor),
         {:ok, _lines} <- same(values.same),
         before = now(site_id),
         :ok <- if(before == values, do: :ok, else: put(actor, site_id, values)) do
      {:ok, %{asked | before: if(before != values, do: before)}}
    else
      {:error, error} -> {:error, error}
      _no_store_of_theirs -> {:error, Ash.Error.Forbidden.exception([])}
    end
  end

  def create(_changeset, _opts, _context), do: {:error, Ash.Error.Forbidden.exception([])}

  defp same(text) do
    case Terms.same(text) do
      {:ok, lines} ->
        {:ok, lines}

      {:error, :too_many_lines} ->
        refused(dgettext_noop("errors", "At most 40 lines."), [])

      {:error, {:one_word, line}} ->
        refused(dgettext_noop("errors", "Line %{line} needs two words with = between them."),
          line: line
        )

      {:error, {:too_long, line}} ->
        refused(dgettext_noop("errors", "A word of line %{line} is longer than 30 letters."),
          line: line
        )
    end
  end

  defp refused(message, vars),
    do: {:error, InvalidAttribute.exception(field: :same, message: message, vars: vars)}
end
