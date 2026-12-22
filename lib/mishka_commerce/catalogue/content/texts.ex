# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Content.Texts do
  @moduledoc "The `texts` of a product's save. The rules are in `MishkaCommerce.Catalogue.Content`."

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCommerce.Catalogue.{Content, ProductText}

  @words [:name, :tagline, :description, :seo_title, :seo_description, :state]
  @former 20
  @numbers 2..40

  @doc "What the texts become, nil when none were given for a product that has them."
  @spec rows([map()] | nil, Content.state()) ::
          {:ok, [Content.row()] | nil} | {:error, [Content.refusal()]}
  def rows(nil, %{current: %{texts: [_ | _]}}), do: {:ok, nil}

  def rows(given, %{site_id: site_id, current: %{texts: held}} = state) do
    [main | _others] = languages = Languages.site(site_id)
    texts = Enum.map(given || [], &%{&1 | language: canonical(&1.language)})

    with :ok <- known(texts, languages),
         :ok <- named(texts, held, main),
         {:ok, rows} <- addressed(Enum.map(texts, &row(&1, held, main)), state) do
      dropped =
        for %{language: language} = text <- held, language not in languages, do: {text, %{}}

      {:ok, rows ++ dropped}
    end
  end

  defp canonical(language) do
    case Languages.canonical(language) do
      {:ok, known} -> known
      _unknown -> language
    end
  end

  defp known(texts, languages) do
    codes = Enum.map(texts, & &1.language)

    refusals =
      for {code, index} <- Enum.with_index(codes),
          message = unknown(code, Enum.take(codes, index), languages),
          do: {index, :language, message, []}

    refused(refusals)
  end

  defp unknown(code, before, languages) do
    cond do
      code in before -> dgettext_noop("errors", "is there twice")
      code not in languages -> dgettext_noop("errors", "is not a language of this site")
      true -> nil
    end
  end

  defp named(texts, held, main) do
    name =
      case Enum.find(texts, &(&1.language == main)) do
        nil -> nil
        text -> Map.get(text, :name, Map.get(held(held, main), :name))
      end

    case blank?(name) do
      true ->
        message = dgettext_noop("errors", "is needed in the store's main language")
        {:error, [{Enum.find_index(texts, &(&1.language == main)), :name, message, []}]}

      false ->
        :ok
    end
  end

  defp held(held, language), do: Enum.find(held, %{}, &(&1.language == language))

  defp row(%{language: language} = text, held, main) do
    row = Enum.find(held, &(&1.language == language))
    words = Map.take(text, @words)

    attrs =
      case language do
        ^main -> Map.put(words, :state, :live)
        _another -> words
      end

    {row, attrs |> with_language(row, language) |> Map.put(:slug, asked(text, row))}
  end

  defp with_language(attrs, nil, language), do: Map.put(attrs, :language, language)
  defp with_language(attrs, _row, _language), do: attrs

  # What the address is to be: one typed, one made from the name, or the one it has.
  defp asked(text, row) do
    kept = row && row.slug
    typed = Map.get(text, :slug)

    case blank?(typed) do
      false when typed == kept -> {:kept, kept}
      false -> {:typed, typed}
      true -> untyped(Map.get(text, :name, row && row.name), text, kept)
    end
  end

  defp untyped(name, text, kept) do
    cond do
      blank?(name) -> {:kept, nil}
      kept != nil and not is_map_key(text, :slug) -> {:kept, kept}
      true -> {:named, name}
    end
  end

  defp addressed(rows, %{site_id: site_id} = state) do
    wanted =
      Enum.map(rows, fn {row, %{slug: asked} = attrs} ->
        {row, attrs, wanted(asked, language(row, attrs), site_id)}
      end)

    taken = wanted |> Enum.flat_map(&candidates/1) |> taken(state)

    {done, refusals} =
      wanted
      |> Enum.with_index()
      |> Enum.map(fn {{row, attrs, wanted}, index} ->
        case free(wanted, language(row, attrs), taken) do
          {:ok, slug} -> {{row, attrs |> Map.put(:slug, slug) |> former(row, state)}, nil}
          {:error, message} -> {nil, {index, :slug, message, []}}
        end
      end)
      |> Enum.unzip()

    with :ok <- refusals |> Enum.reject(&is_nil/1) |> refused(), do: {:ok, done}
  end

  defp language(nil, attrs), do: attrs.language
  defp language(row, _attrs), do: row.language

  defp wanted({:kept, slug}, _language, _site_id), do: {:kept, slug}

  defp wanted({:typed, typed}, language, site_id) do
    case slug(typed, language, site_id) do
      {:ok, slug} -> {:typed, slug}
      {:error, reason} -> {:error, MishkaSlug.Messages.error(reason)}
    end
  end

  # A name in letters no language of the site is written in still gets an address.
  defp wanted({:named, name}, language, site_id) do
    case slug(name, language, site_id) do
      {:ok, slug} -> {:named, slug}
      {:error, _reason} -> {:named, "product"}
    end
  end

  defp slug(text, language, site_id) do
    MishkaSlug.slugify(text,
      language: language,
      locales: Languages.site(site_id),
      script_resolver: {Languages, :scripts, []},
      max_length: 80
    )
  end

  defp candidates({_row, _attrs, {:typed, slug}}), do: [slug]
  defp candidates({_row, _attrs, {:named, slug}}), do: [slug | numbered(slug)]
  defp candidates(_kept), do: []

  defp numbered(slug), do: Enum.map(@numbers, &"#{slug}-#{&1}")

  defp taken([], _state), do: MapSet.new()

  defp taken(slugs, %{id: id, site_id: site_id}) do
    ProductText
    |> Ash.Query.filter(slug in ^slugs and product_id != ^id)
    |> Ash.Query.select([:language, :slug])
    |> Ash.read!(tenant: site_id, authorize?: false)
    |> MapSet.new(&{&1.language, &1.slug})
  end

  defp free({:kept, slug}, _language, _taken), do: {:ok, slug}
  defp free({:error, message}, _language, _taken), do: {:error, message}

  defp free({:typed, slug}, language, taken) do
    case MapSet.member?(taken, {language, slug}) do
      true -> {:error, dgettext_noop("errors", "another product has this address")}
      false -> {:ok, slug}
    end
  end

  defp free({:named, slug}, language, taken) do
    free = Enum.find([slug | numbered(slug)], &(not MapSet.member?(taken, {language, &1})))
    {:ok, free || "#{slug}-#{System.unique_integer([:positive])}"}
  end

  # An address nobody ever saw is not kept.
  defp former(%{slug: slug} = attrs, %{slug: before, former_slugs: former}, %{published?: true})
       when before not in [nil, slug] do
    kept = [before | former] |> Enum.uniq() |> List.delete(slug) |> Enum.take(@former)
    Map.put(attrs, :former_slugs, kept)
  end

  defp former(attrs, _row, _state), do: attrs

  defp blank?(text), do: is_nil(text) or String.trim(text) == ""

  defp refused([]), do: :ok
  defp refused(refusals), do: {:error, refusals}
end
