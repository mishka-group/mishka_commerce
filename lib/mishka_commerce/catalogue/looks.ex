# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Looks do
  @moduledoc """
  Reads what a look is worked out of (`MishkaCommerce.Catalogue.Look`), for a whole list at once: the products, their
  options, their photos and the files of them, four queries a store whatever the number of rows. It is behind the
  calculation `look` of a product and a variant, which is the way in.

  ## What an untouched product has

  A colour of the palette, picked by the product's id, so it is the same one each time, and the icon of its kind. Both are
  open: a `MishkaCommerce.Plugin.Palette` gives a store its own colours, and a `MishkaCommerce.Plugin.ProductKind` says the
  `icon` of its products.

  ## The icons

  The drawn ones of Commerce, and every icon of the core's library (`MishkaCmsCore.Runtime.Authoring.Icons`), which a
  package adds a set to.
  """

  import Ash.Expr, only: [ref: 1]

  require Ash.Query

  alias MishkaCmsCore.Runtime.Authoring.Icons, as: Library
  alias MishkaCmsCore.Runtime.Media
  alias MishkaCommerce.Catalogue.{Kinds, Look, OptionType, Photo, Product}
  alias MishkaCommerce.{Failure, Plugins}
  alias MishkaCommerce.Plugin.Palette
  alias MishkaCommerceWeb.UIAdapter.Icons, as: Drawn

  @palette ~w(#e6dcc8 #8f9f7c #c98a6b #7f93a6 #d8c49a #a98aa0 #7fa39a #b98f7a)
  @offered ~w(box cup bowl plate pot vase leaf brush gift book beaker tag star spark sun phone laptop puzzle key file)
  @most_colors 24

  @doc "The facts of each product among `ids`, by its id."
  @spec facts([String.t()], String.t()) :: %{String.t() => Look.facts()}
  def facts(ids, site_id) do
    Product
    |> rows(ids, site_id, :id, [:id, :kind, :icon, :color])
    |> of_products(site_id)
  end

  @doc "The facts of these `products`, read already with their `kind`, `icon` and `color`."
  @spec of_products([map()], String.t()) :: %{String.t() => Look.facts()}
  def of_products(products, site_id) do
    ids = Enum.map(products, & &1.id)
    options = rows(OptionType, ids, site_id, :product_id, [:product_id, :name, :looks, :position])

    photos =
      rows(Photo, ids, site_id, :product_id, [:product_id, :variant_id, :media_id, :position])

    paths = paths(Enum.map(photos, & &1.media_id) ++ Enum.flat_map(options, &media/1), site_id)

    options = options |> Enum.sort_by(& &1.position) |> Enum.group_by(& &1.product_id)
    photos = photos |> Enum.sort_by(& &1.position) |> Enum.group_by(& &1.product_id)
    colors = palette(site_id)
    icons = Kinds.icons(site_id)

    Map.new(products, fn %{id: id} = product ->
      shown =
        for photo <- photos[id] || [], path = paths[photo.media_id], do: {photo.variant_id, path}

      facts = %{
        color: product.color,
        icon: product.icon,
        untouched: untouched(id, colors),
        usual: Map.get(icons, product.kind, usual_icon()),
        main: main(shown),
        shared: shown |> Enum.filter(&match?({nil, _path}, &1)) |> main(),
        photos: shown |> Enum.reverse() |> Map.new() |> Map.delete(nil),
        options: Enum.map(options[id] || [], &{&1.name, swatches(&1.looks, paths)})
      }

      {id, facts}
    end)
  end

  defp main([{_variant_id, path} | _more]), do: path
  defp main([]), do: nil

  defp rows(_resource, [], _site_id, _key, _select), do: []

  defp rows(resource, ids, site_id, key, select) do
    resource
    |> Ash.Query.filter(^ref(key) in ^Enum.uniq(ids))
    |> Ash.Query.select(select)
    |> Ash.read!(tenant: site_id, authorize?: false)
  end

  defp media(%{looks: looks}), do: for({_value, %{"media_id" => id}} <- looks || %{}, id, do: id)

  @doc "The path of each picture among `ids` that the site's library still has, by its id."
  @spec paths([String.t()], String.t()) :: %{String.t() => String.t()}
  def paths([], _site_id), do: %{}

  def paths(ids, site_id) do
    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(id in ^Enum.uniq(ids) and type == :images)
    |> Ash.Query.select([:id, :relative_path])
    |> Ash.read!(page: false)
    |> Map.new(&{&1.id, &1.relative_path})
  end

  @doc "The colour and the picture of each value of an option, of the `looks` it keeps and the `paths` of its pictures."
  @spec swatches(map() | nil, %{String.t() => String.t()}) :: %{String.t() => Look.swatch()}
  def swatches(looks, paths) do
    Map.new(looks || %{}, fn {value, look} ->
      {value, %{color: look["color"], photo: paths[look["media_id"]]}}
    end)
  end

  @doc "What a seller picks a colour from, and what an uncoloured product gets one of. A plugin of the store may bring its own."
  @spec palette(String.t() | nil) :: [String.t(), ...]
  def palette(site_id) do
    with [plugin | _others] <- Plugins.all(Palette, site_id),
         {:ok, colors} when is_list(colors) <- Failure.guarded(plugin, :colors, [site_id]),
         [_one | _more] = colors <- readable(colors) do
      colors
    else
      _none_or_failed -> @palette
    end
  end

  defp readable(colors) do
    for typed <- Enum.take(colors, @most_colors),
        {:ok, color} <- [Look.color(typed)],
        uniq: true,
        do: color
  end

  @doc "The colour of `colors` that a product nobody gave one has, the same one each time."
  @spec untouched(String.t() | nil, [String.t(), ...]) :: String.t()
  def untouched(nil, [first | _more]), do: first
  def untouched(id, colors), do: Enum.at(colors, :erlang.phash2(id, length(colors)))

  @doc "The icon of a product whose kind says none."
  @spec usual_icon() :: String.t()
  def usual_icon, do: "box"

  @doc "The icons a seller is offered first. `find_icons/2` has the rest."
  @spec icons() :: [String.t()]
  def icons, do: @offered

  @doc "The icons of the core's library whose name holds `text`, `most` of them."
  @spec find_icons(String.t(), pos_integer()) :: [String.t()]
  def find_icons(text, most \\ 20), do: Library.search(text, limit: most)

  @doc "Whether `icon` can be drawn: one of Commerce's, or of the core's library."
  @spec icon?(term()) :: boolean()
  def icon?(icon) when is_binary(icon), do: is_binary(Drawn.path(icon)) or Library.known?(icon)
  def icon?(_other), do: false
end
