# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Helpers.Address do
  @moduledoc "The address made from a name, and the next ones to try when it is taken: `mugs`, `mugs-2`, `mugs-3`."

  alias MishkaCmsCore.Runtime.Languages

  @numbers 2..40

  @doc "The address of `text` in a language of the site."
  @spec slug(String.t(), String.t(), String.t()) :: {:ok, String.t()} | {:error, term()}
  def slug(text, language, site_id) do
    MishkaSlug.slugify(text,
      language: language,
      locales: Languages.site(site_id),
      script_resolver: {Languages, :scripts, []},
      max_length: 80
    )
  end

  @doc "The address with a number behind it, from 2 on."
  @spec numbered(String.t()) :: [String.t()]
  def numbered(slug), do: Enum.map(@numbers, &"#{slug}-#{&1}")

  @doc "The first of `slug` and its numbered ones that `taken?` says no to."
  @spec free(String.t(), (String.t() -> boolean())) :: String.t()
  def free(slug, taken?) do
    Enum.find([slug | numbered(slug)], &(not taken?.(&1))) ||
      "#{slug}-#{System.unique_integer([:positive])}"
  end
end
