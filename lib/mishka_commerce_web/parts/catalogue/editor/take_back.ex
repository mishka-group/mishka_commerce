# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.TakeBack do
  @moduledoc """
  The Undo of a save of the product editor. It writes the product as it was before that save, by the same save, and only
  while nobody changed it since:

      undo = TakeBack.offer(before, now)
      Toast.push(socket, :ok, said, undo: undo)
      TakeBack.run(undo, user)

  It is offered for a save that can be taken back whole. One that took a variant away is not: its stock numbers went with
  it. Neither is one that changed where the product stands (`status`) or what its kind keeps, which have presses of their
  own. Nor is one that took the product out of a collection, where its place in the order is gone, or one that took somebody
  else's save in with it, since theirs would go too. A collection the save put it in is left again, and no other.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Resource.Info
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Product, ProductSheet}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Check, Draft, Words}

  @same [:status, :kind, :kind_data]

  @typedoc "The product before the save, and as the save left it."
  @type t :: {:product_save, Product.t(), Product.t()}

  @doc "What the Undo of the save from `before` to `now` stands for, or nothing when it cannot be taken back whole."
  @spec offer(Product.t() | nil, Product.t()) :: t() | nil
  def offer(nil, _made), do: nil

  def offer(before, now) do
    kept = Map.new(now.variants, &{&1.id, &1.kind_data})

    whole? =
      Enum.all?(before.variants, &(kept[&1.id] == &1.kind_data and is_map_key(kept, &1.id)))

    same? = Map.take(before, @same) == Map.take(now, @same)

    left = Words.in_collections(before) -- Words.in_collections(now)

    if whole? and same? and left == [] and now.version == before.version + 1,
      do: {:product_save, before, now}
  end

  @doc "Takes the save back as `user`, or says why it stays."
  @spec run(t(), map()) :: {:ok, Product.t()} | {:error, String.t() | Ash.Error.t()}
  def run(
        {:product_save, %{id: id, site_id: site_id} = before, %{version: version} = saved},
        user
      ) do
    case ProductSheet.read(id, user) do
      {:ok, %{version: ^version} = now} ->
        MishkaCommerce.update_product(now, before |> as_it_was() |> out_of(before, saved, now),
          tenant: site_id,
          actor: Keyword.fetch!(Reader.acting(user, site_id), :actor)
        )

      {:ok, _changed} ->
        {:error, gettext("Somebody changed this product since, so the save stays.")}

      :none ->
        {:error, gettext("This product is not here any more.")}
    end
  end

  defp out_of(facts, before, saved, now) do
    [was, became, here] = Enum.map([before, saved, now], &Words.in_collections/1)

    if Enum.sort(was) == Enum.sort(became),
      do: facts,
      else: Map.put(facts, :collection_ids, Words.together(was, became, here))
  end

  defp as_it_was(%{site_id: site_id, listed: %{currency: currency}} = before) do
    languages = Languages.site(site_id)

    about = %{
      site_id: site_id,
      languages: languages,
      currency: currency,
      variant_kind: nil,
      follows_parts?: false
    }

    Product
    |> Info.action(:update)
    |> Map.fetch!(:accept)
    |> then(&Map.take(before, &1 -- @same))
    |> Map.put(:content, before |> Draft.from(languages) |> Check.content(about))
  end
end
