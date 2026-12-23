# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Swatches do
  @moduledoc """
  What the values of an option look like, the `looks` of a product's save: `%{"Moss" => %{color: "#8f9f7c"}}`, or a `media_id`,
  a picture of the site's library.

  A colour is kept as `MishkaCommerce.Catalogue.Look.color/1` reads it, and a value with nothing of its own is left out. A
  row that gives no `looks` keeps those of the values it still has. A picture that was thrown away since goes from the value
  without a word, and one that never was in the library is refused.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Content
  alias MishkaCommerce.Catalogue.Content.Options
  alias MishkaCommerce.Catalogue.{Look, Looks}
  alias MishkaCommerce.Helpers.Shapes

  @doc "The `rows` of the options with the looks of what was `given` for each."
  @spec put([Content.row()], [map()], String.t()) ::
          {:ok, [Content.row()]} | {:error, [Content.refusal()]}
  def put(rows, given, site_id) do
    read = rows |> Enum.zip(given) |> Enum.map(&read/1)
    paths = Looks.paths(for({_row, looks} <- read, id <- media(looks), do: id), site_id)

    refusals =
      for {{{row, _attrs}, looks}, index} <- Enum.with_index(read),
          {value, look} <- looks,
          message = wrong(look, held(row, value), paths),
          do: {index, :looks, message, [value: value]}

    if refusals == [],
      do:
        {:ok,
         for({{row, attrs}, looks} <- read, do: {row, Map.put(attrs, :looks, kept(looks, paths))})},
      else: {:error, refusals}
  end

  defp read({{row, %{values: values}} = written, given}) do
    looks =
      case given do
        %{looks: %{} = looks} -> looks
        _left_out -> (row && row.looks) || %{}
      end

    looks =
      for {value, %{} = look} <- looks,
          value = Options.tidy(value),
          value in values,
          do: {value, look(look)}

    {written, looks}
  end

  defp look(look) do
    %{"color" => color(Shapes.at(look, :color)), "media_id" => filled(Shapes.at(look, :media_id))}
  end

  defp color(typed) do
    case filled(typed) && Look.color(typed) do
      nil -> nil
      {:ok, color} -> color
      :error -> :wrong
    end
  end

  defp filled(""), do: nil
  defp filled(value), do: value

  defp media(looks), do: for({_value, %{"media_id" => id}} <- looks, uuid?(id), do: id)

  defp uuid?(id), do: match?({:ok, _id}, Ecto.UUID.cast(id))

  defp held(nil, _value), do: nil
  defp held(%{looks: looks}, value), do: get_in(looks, [Access.key(value, %{}), "media_id"])

  defp wrong(%{"color" => :wrong}, _held, _paths),
    do: dgettext_noop("errors", "%{value} needs a colour such as #8f9f7c")

  defp wrong(%{"media_id" => nil}, _held, _paths), do: nil
  defp wrong(%{"media_id" => id}, id, _paths), do: nil
  defp wrong(%{"media_id" => id}, _held, paths) when is_map_key(paths, id), do: nil

  defp wrong(_look, _held, _paths),
    do: dgettext_noop("errors", "%{value} needs a picture of this site's library")

  defp kept(looks, paths) do
    for {value, %{"color" => color, "media_id" => id}} <- looks,
        look = %{"color" => color, "media_id" => paths[id] && id},
        look = Map.reject(look, fn {_name, kept} -> is_nil(kept) end),
        look != %{},
        into: %{},
        do: {value, look}
  end

  @doc "The `validator:` of the kept looks: a colour, a picture or both for each value, and nothing else."
  @spec looks_field(atom(), term()) :: {:ok, atom(), map()} | {:error, atom(), String.t()}
  def looks_field(field, looks) do
    if is_map(looks) and Enum.all?(looks, &look?/1),
      do: {:ok, field, looks},
      else: {:error, field, dgettext_noop("errors", "is not what a value looks like")}
  end

  defp look?({value, %{} = look}) when is_binary(value) do
    look != %{} and
      Enum.all?(look, fn
        {"color", color} -> match?({:ok, ^color}, Look.color(color))
        {"media_id", id} -> uuid?(id)
        _other -> false
      end)
  end

  defp look?(_other), do: false
end
