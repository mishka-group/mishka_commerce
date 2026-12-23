# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Look do
  @moduledoc """
  What a product or a variant looks like wherever it stands: a row of the stock, a card of the shop, a line of an order.
  One shape, worked out in one place, so no page decides for itself. A read loads it:

      MishkaCommerce.list_variants(tenant: site_id, load: [:look])
      #=> %Look{from: "option", photo: nil, color: "#8f9f7c", ink: "#4a463c", icon: "cup"}

  `Product`, `Variant` and `MishkaCommerce.Stock.Shelf` have it, and `MishkaCommerceWeb.Components.swatch/1` draws it
  (`look={variant.look}`).

  | What is shown | From | Where a seller changes it |
  |---|---|---|
  | the variant's own photo | `"variant"` | a photo of the product that shows this variant |
  | the product's main photo | `"photo"` | the first photo of the product; for a variant, the first that shows no other one |
  | the picture of its option value | `"swatch"` | the value, in the product's options |
  | the colour of its option value, with the icon | `"option"` | the value, in the product's options |
  | the product's colour, with the icon | `"product"` | "Tile" of the product |
  | a colour of the palette, with the icon | `"palette"` | nothing: it is what nobody chose |

  A look always has a `color` and an `icon`, whatever is shown, so a small square or a page that waits for the photo has
  something to draw. `ink` is what is readable on the colour, for any colour.

  A colour is six digits, `#8f9f7c`, and nothing else is ever kept or written into a style. It is no name: a value called
  Moss says nothing here until the seller gives it a colour. The value's name always stands beside its colour, since a
  colour alone tells nothing to who does not see it.

  What a line of an order was sold with is kept with it by `keep/1` and read back by `kept/1`.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.Shapes

  @dark "#4a463c"
  @light "#ffffff"
  @hex ~r/\A#[0-9a-f]{6}\z/
  @short ~r/\A#[0-9a-f]{3}\z/
  @readable 3.0

  guardedstruct authorized_fields: true, json: true do
    field :from, String.t(),
      enforce: true,
      derives: "validate(enum=String[variant::photo::swatch::option::product::palette])",
      doc: "Which part of the product it is of."

    field :photo, String.t(),
      derives: "validate(optional=[string, max_len=2000])",
      doc: "The address of the picture that is drawn, or nothing for a tile."

    field :color, String.t(), enforce: true, validator: {__MODULE__, :color_field}
    field :ink, String.t(), enforce: true, validator: {__MODULE__, :color_field}

    field :icon, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z][a-z0-9-]{0,79}$)",
      doc: "An icon of Commerce, `cup`, or a class of the core's icon library, `hero-gift`."
  end

  @typedoc """
  What a look is worked out of: the `color` and the `icon` that were chosen for the product, with those it has when
  nobody chose (`untouched`, `usual`), the path of its `main` photo, of the first that is of no one variant (`shared`) and of
  the photo of each variant (`photos`), and its
  `options` in their order, each `{name, %{value => swatch}}`.
  """
  @type facts :: %{
          color: String.t() | nil,
          icon: String.t() | nil,
          untouched: String.t(),
          usual: String.t(),
          main: String.t() | nil,
          shared: String.t() | nil,
          photos: %{String.t() => String.t()},
          options: [{String.t(), %{String.t() => swatch()}}]
        }

  @typedoc "What an option value has of its own, either or both."
  @type swatch :: %{optional(:color) => String.t() | nil, optional(:photo) => String.t() | nil}

  @doc "The look of a product."
  @spec of(facts()) :: t()
  def of(%{main: main} = facts), do: made(photo("photo", main), facts, %{})

  @doc "The look of its variant `id` with these `option_values`, by the option's name."
  @spec of(facts(), String.t() | nil, map() | nil) :: t()
  def of(%{shared: shared, photos: photos} = facts, id, option_values) do
    swatch = swatch(facts, option_values || %{})

    shown =
      photo("variant", photos[id]) || photo("photo", shared) || photo("swatch", swatch[:photo])

    made(shown, facts, swatch)
  end

  defp photo(_from, nil), do: nil
  defp photo(from, path), do: {from, path}

  defp made(shown, %{icon: icon, usual: usual} = facts, swatch) do
    {from_color, color} = color(swatch[:color], facts)
    {from, photo} = shown || {from_color, nil}

    struct!(__MODULE__,
      from: from,
      photo: photo,
      color: color,
      ink: ink(color),
      icon: icon || usual
    )
  end

  defp color(color, _facts) when is_binary(color), do: {"option", color}
  defp color(_none, %{color: color}) when is_binary(color), do: {"product", color}
  defp color(_none, %{untouched: color}), do: {"palette", color}

  @doc """
  What the values of a variant have of their own: the colour of the first option that gives one, and the picture of the
  first that has one.
  """
  @spec swatch(facts(), map()) :: swatch()
  def swatch(%{options: options}, option_values) do
    swatches = for {name, values} <- options, do: values[option_values[name]] || %{}

    %{
      color: Enum.find_value(swatches, & &1[:color]),
      photo: Enum.find_value(swatches, & &1[:photo])
    }
  end

  @doc """
  A colour as a person types it, as it is kept: `#8F9F7C`, `8f9f7c` and `#abc` are colours, a name and any other CSS is
  not.

      iex> MishkaCommerce.Catalogue.Look.color(" #8F9F7C ")
      {:ok, "#8f9f7c"}
      iex> MishkaCommerce.Catalogue.Look.color("abc")
      {:ok, "#aabbcc"}
      iex> MishkaCommerce.Catalogue.Look.color("red;position:fixed")
      :error
  """
  @spec color(term()) :: {:ok, String.t()} | :error
  def color(typed) when is_binary(typed) do
    hex = "#" <> (typed |> String.trim() |> String.trim_leading("#") |> String.downcase())

    cond do
      hex =~ @hex ->
        {:ok, hex}

      hex =~ @short ->
        doubled = hex |> String.graphemes() |> tl() |> Enum.map_join(&(&1 <> &1))
        {:ok, "#" <> doubled}

      true ->
        :error
    end
  end

  def color(_hostile), do: :error

  @doc "The `validator:` of a colour: six digits after a `#`."
  @spec color_field(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def color_field(field, value) do
    if is_binary(value) and value =~ @hex,
      do: {:ok, field, value},
      else: {:error, field, dgettext_noop("errors", "is a colour such as #8f9f7c")}
  end

  @doc """
  What is readable on a colour: the design's dark ink, or white where that is too close to it. An icon has a contrast of
  3 to 1 at least on every colour there is.

      iex> MishkaCommerce.Catalogue.Look.ink("#e6dcc8")
      "#4a463c"
      iex> MishkaCommerce.Catalogue.Look.ink("#343846")
      "#ffffff"
  """
  @spec ink(String.t()) :: String.t()
  def ink(color), do: if(contrast(color, @dark) >= @readable, do: @dark, else: @light)

  @doc "How far two colours stand apart, 1 to 21, as WCAG counts it."
  @spec contrast(String.t(), String.t()) :: float()
  def contrast(one, other) do
    [far, near] = [luminance(one), luminance(other)] |> Enum.sort(:desc)
    (far + 0.05) / (near + 0.05)
  end

  defp luminance("#" <> digits) do
    <<red, green, blue>> = Base.decode16!(digits, case: :mixed)
    0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  end

  defp linear(channel) when channel <= 10, do: channel / 255 / 12.92
  defp linear(channel), do: :math.pow((channel / 255 + 0.055) / 1.055, 2.4)

  @doc "A look as it is kept with what was sold."
  @spec keep(t() | nil) :: map() | nil
  def keep(nil), do: nil
  def keep(%{__struct__: __MODULE__} = look), do: Shapes.to_data(look)
  def keep(%{} = kept), do: kept

  @doc "A look that was kept, or nothing when there is none or it is not one."
  @spec kept(map() | nil) :: t() | nil
  def kept(%{__struct__: __MODULE__} = look), do: look

  def kept(%{} = kept) do
    case builder(kept) do
      {:ok, look} -> look
      {:error, _not_one} -> nil
    end
  end

  def kept(_none), do: nil
end
