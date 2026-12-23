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
  own. Nor is one that took somebody else's save in with it, since theirs would go too.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Resource.Info
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Product, ProductSheet}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Check, Draft}

  @same [:status, :kind, :kind_data]

  @typedoc "The product before the save, and the version the save gave it."
  @type t :: {:product_save, Product.t(), pos_integer()}

  @doc "What the Undo of the save from `before` to `now` stands for, or nothing when it cannot be taken back whole."
  @spec offer(Product.t() | nil, Product.t()) :: t() | nil
  def offer(nil, _made), do: nil

  def offer(before, now) do
    kept = Map.new(now.variants, &{&1.id, &1.kind_data})

    whole? =
      Enum.all?(before.variants, &(kept[&1.id] == &1.kind_data and is_map_key(kept, &1.id)))

    same? = Map.take(before, @same) == Map.take(now, @same)

    if whole? and same? and now.version == before.version + 1,
      do: {:product_save, before, now.version}
  end

  @doc "Takes the save back as `user`, or says why it stays."
  @spec run(t(), map()) :: {:ok, Product.t()} | {:error, String.t() | Ash.Error.t()}
  def run({:product_save, %{id: id, site_id: site_id} = before, version}, user) do
    case ProductSheet.read(id, user) do
      {:ok, %{version: ^version} = now} ->
        MishkaCommerce.update_product(now, as_it_was(before),
          tenant: site_id,
          actor: Keyword.fetch!(Reader.acting(user, site_id), :actor)
        )

      {:ok, _changed} ->
        {:error, gettext("Somebody changed this product since, so the save stays.")}

      :none ->
        {:error, gettext("This product is not here any more.")}
    end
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
