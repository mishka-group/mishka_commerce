# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Kinds do
  @moduledoc """
  What a product's kind decides, asked the same way for the built-in `physical` and for a plugin's
  (`MishkaCommerce.Plugin.ProductKind`). No caller asks a plugin itself.

  A kind whose plugin the store switched off, or that fails, sells nothing: `can_sell/3` refuses, and
  a line of it counts as one with no stock and no parcel. What was sold before stays as it is.

  What a kind keeps on a product (`kind_data`) is not sealed, so a value for a secret field of its settings is
  refused.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Plugin.ProductKind
  alias MishkaCommerce.Plugin.ProductKind.Sold

  @physical "physical"

  @doc "The kind every store has: goods with stock, a weight and a parcel."
  @spec physical() :: String.t()
  def physical, do: @physical

  @doc "The keys a product of the store may have, `physical` first."
  @spec keys(String.t()) :: [String.t()]
  def keys(site_id), do: [@physical | Enum.map(Plugins.infos(ProductKind, site_id), & &1.key)]

  @doc "The icon of a product of each kind the store has, by the kind's key."
  @spec icons(String.t() | nil) :: %{String.t() => String.t()}
  def icons(site_id),
    do: ProductKind |> Plugins.infos(site_id) |> Map.new(&{&1.key, &1.icon})

  @doc "Whether a product of the store may be of `kind`."
  @spec known?(String.t(), String.t()) :: boolean()
  def known?(kind, site_id), do: kind in keys(site_id)

  @doc """
  The kinds a product of the store may be of, for a person to pick from: `{key, label, summary}`, each in the reader's
  language, `physical` first.
  """
  @spec choices(String.t()) :: [{String.t(), String.t(), String.t()}]
  def choices(site_id) do
    physical =
      {@physical, gettext("Physical goods"), gettext("It has stock, a weight and a parcel.")}

    [
      physical
      | Enum.map(Plugins.infos(ProductKind, site_id), &{&1.key, said(&1.label), said(&1.summary)})
    ]
  end

  defp said(words), do: Gettext.gettext(MishkaCmsCore.Gettext, words)

  @doc """
  The guarded_struct of what `kind` keeps for a product or a variant (`c:MishkaCommerce.Plugin.ProductKind.editor_section/1`),
  or nothing: it keeps none, the store has it off, or it failed.
  """
  @spec section(String.t(), :product | :variant, String.t()) :: module() | nil
  def section(@physical, _of, _site_id), do: nil

  def section(kind, of, site_id) do
    with {:ok, plugin} <- Plugins.fetch(ProductKind, kind, site_id),
         {:ok, section} <- Failure.guarded(plugin, :editor_section, [of]) do
      section
    else
      _off_or_failed -> nil
    end
  end

  @doc """
  What a kind keeps for a product or a variant, checked by the struct the kind gives for it
  (`c:MishkaCommerce.Plugin.ProductKind.editor_section/1`), as a plain map to store.
  """
  @spec cast(String.t(), :product | :variant, map(), String.t()) ::
          {:ok, map()} | {:error, String.t()}
  def cast(@physical, _of, _data, _site_id), do: {:ok, %{}}

  def cast(kind, of, data, site_id) do
    with {:ok, plugin} <- Plugins.fetch(ProductKind, kind, site_id),
         {:ok, section} <- Failure.guarded(plugin, :editor_section, [of]) do
      checked(section, data)
    else
      _off_or_failed -> {:error, dgettext_noop("errors", "needs a kind this store has on")}
    end
  end

  defp checked(nil, _data), do: {:ok, %{}}

  defp checked(section, data) do
    case secret?(section, data) || section.builder(data) do
      true -> {:error, dgettext_noop("errors", "cannot hold a key or a password")}
      {:ok, struct} -> {:ok, plain(struct)}
      {:error, _errors} -> {:error, dgettext_noop("errors", "is not what this kind asks for")}
    end
  end

  defp secret?(section, data) do
    names = Secret.names(section)
    Enum.any?(data, fn {name, value} -> to_string(name) in names and value not in [nil, ""] end)
  end

  defp plain(%struct{} = value) when struct in [Date, DateTime, NaiveDateTime, Time, Decimal],
    do: to_string(value)

  defp plain(%_struct{} = value), do: value |> Map.from_struct() |> plain()

  defp plain(value) when is_map(value),
    do: Map.new(value, fn {k, v} -> {to_string(k), plain(v)} end)

  defp plain(value) when is_list(value), do: Enum.map(value, &plain/1)
  defp plain(value), do: value

  @doc "Whether a line of it goes in a parcel, and so needs an address and a rate."
  @spec needs_delivery?(Sold.t()) :: boolean()
  def needs_delivery?(sold), do: decided?(sold, :needs_delivery?)

  @doc "Whether its units are counted."
  @spec tracks_stock?(Sold.t()) :: boolean()
  def tracks_stock?(sold), do: decided?(sold, :tracks_stock?)

  defp decided?(%Sold{kind: @physical}, _question), do: true

  defp decided?(%Sold{kind: kind, site_id: site_id} = sold, question) do
    with {:ok, plugin} <- Plugins.fetch(ProductKind, kind, site_id),
         {:ok, answer} when is_boolean(answer) <- Failure.guarded(plugin, question, [sold]) do
      answer
    else
      _off_or_failed -> false
    end
  end

  @doc "Whether `quantity` of it may be put in a cart now, else a sentence for the buyer."
  @spec can_sell(Sold.t(), pos_integer()) :: :ok | {:refuse, String.t()}
  def can_sell(%Sold{kind: @physical}, _quantity), do: :ok

  def can_sell(%Sold{kind: kind, site_id: site_id} = sold, quantity) do
    with {:ok, plugin} <- Plugins.fetch(ProductKind, kind, site_id),
         {:ok, answer} <- Failure.guarded(plugin, :can_sell, [sold, quantity]) do
      sellable(answer)
    else
      _off_or_failed -> sellable(nil)
    end
  end

  defp sellable(:ok), do: :ok
  defp sellable({:refuse, sentence}) when is_binary(sentence), do: {:refuse, sentence}

  defp sellable(_wrong),
    do: {:refuse, gettext("This can't be bought right now.")}
end
