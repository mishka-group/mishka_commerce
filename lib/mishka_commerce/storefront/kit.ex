# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.Kit do
  @moduledoc """
  The blocks of the shop, as a UI kit of the CMS: `priv/cms_ui_kits/mishka_commerce.json`, which `MishkaCommerce.Provision` installs
  for a site that lacks them, and the card of the page Storefront offers a newer one of
  (`MishkaCmsCore.Runtime.Handlers.UiKitUpgrade`). A block a seller edited is never written over by itself.

  **The bundle is made, never edited**: its sources are one folder a block in `priv/kit_src/`, and
  `mix mishka_commerce.kit.build` writes it. `docs/agents/storefront.md` says how to change one.

  Beside it are the words the shop ships in other languages (`words/0`) and the texts a page of rules starts from (`policy/2`),
  both plain JSON in `priv/storefront/`, read once, as a release never changes them while it runs. What a page hands a block by itself is
  no setting of `blocks/0`, since no seller chooses it.
  """

  alias MishkaCmsCore.Runtime.Handlers.UiKitHandler
  alias MishkaCmsCore.Runtime.States.TranslationsState

  @doc "Where the bundle is."
  @spec bundle_path() :: String.t()
  def bundle_path, do: priv(["cms_ui_kits", "mishka_commerce.json"])

  @doc "Every block of the kit by its name, with what it is for, as the bundle has them."
  @spec blocks() :: [
          %{
            name: String.t(),
            description: String.t(),
            dependencies: [String.t()],
            settings: [map()]
          }
        ]
  def blocks do
    for %{"name" => name} = block <- read(bundle_path())["components"],
        do: %{
          name: name,
          description: block["description"],
          dependencies: block["dependencies"],
          settings: Enum.flat_map(block["attrs"], &setting/1)
        }
  end

  defp setting(%{"name" => name, "type" => type, "opts" => %{"doc" => doc} = opts})
       when type != "any" and name != "language",
       do: [
         %{"name" => name, "doc" => doc, "default" => opts["default"], "values" => opts["values"]}
       ]

  defp setting(_from_the_page), do: []

  @doc "Writes every block of the bundle over what the site has: for a seed and a test, not for a site somebody edits."
  @spec install!(String.t()) :: {:ok, map()} | {:error, term()}
  def install!(site_id), do: UiKitHandler.install_kit!(bundle_path(), site_id: site_id)

  @doc "The words Commerce ships in its languages, those of its emails too, `%{key => %{language => text}}`; the key is the English."
  @spec words() :: %{String.t() => %{String.t() => String.t()}}
  def words, do: Map.merge(read(priv(["storefront", "words.json"])), mail_words())

  @doc "The words of the emails alone (`MishkaCommerce.Mail.Writer`)."
  @spec mail_words() :: %{String.t() => %{String.t() => String.t()}}
  def mail_words, do: read(priv(["mail", "words.json"]))

  @doc "The text a page of rules starts from, in the language of the store or the nearest there is (`nearest/2`), else in English."
  @spec policy(String.t(), %{
          :name => String.t(),
          :language => String.t(),
          optional(atom()) => term()
        }) :: [
          %{title: String.t(), text: String.t()}
        ]
  def policy(slug, %{name: name, language: language} = store) do
    texts = priv(["storefront", "policies.json"]) |> read() |> Map.get(slug, %{})

    for %{"title" => title, "text" => text} <- nearest(texts, language) || texts["en"] || [],
        do: %{title: title, text: filled(text, name, store[:seller] || "")}
  end

  defp filled(text, name, seller) do
    text
    |> String.replace("%{store}", name)
    |> String.replace("%{seller}", seller)
    |> String.replace(~r/\n{3,}/, "\n\n")
  end

  @doc "What `said`, a map by language, says in `language` or in the first one it falls back to: `es` for `es-MX`, and never `zh` for `zh-Hant`."
  @spec nearest(%{String.t() => said}, String.t()) :: said | nil when said: term()
  def nearest(said, language),
    do: nil |> TranslationsState.chain(language) |> Enum.find_value(&said[&1])

  @doc "Whether Commerce ships every one of `words/0` in `language`, or in one it falls back to. They are written in English."
  @spec ships?(String.t()) :: boolean()
  def ships?("en" <> _region), do: true
  def ships?(language), do: Enum.all?(words(), fn {_key, said} -> nearest(said, language) end)

  defp priv(path), do: Path.join([:code.priv_dir(:mishka_commerce) | path])

  # sobelow_skip ["Traversal.FileModule"]
  defp read(path) do
    key = {__MODULE__, path}

    case :persistent_term.get(key, nil) do
      nil -> path |> File.read!() |> Jason.decode!() |> tap(&:persistent_term.put(key, &1))
      kept -> kept
    end
  end
end
