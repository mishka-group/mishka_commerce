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

  The words of a block are the keys it asks for (`keys/0`), in English, translated on the CMS page Translations. The bundle is read once,
  as a release never changes it while it runs. What a page hands a block by itself is no setting of `blocks/0`, since no seller chooses it.
  """

  alias MishkaCmsCore.Runtime.ExtensionProvision
  alias MishkaCmsCore.Runtime.Handlers.UiKitHandler
  alias MishkaCmsCore.Runtime.Translations

  @asks [:template, :helpers, :events, :infos]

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

  @doc "Writes the blocks the site has none of. One a seller changed, or put away, stays as it is."
  @spec bring!(String.t()) :: [String.t()]
  def bring!(site_id) do
    blocks_alone = %{
      app: :mishka_commerce,
      section: "commerce",
      bundle_path: bundle_path(),
      pages: fn _site -> [] end
    }

    %{components: names} = ExtensionProvision.ensure!(blocks_alone, site_id)
    names
  end

  @doc "The words the blocks ask for, `t(\"...\")` in a template or a helper, as the CMS reads them off a block it saves."
  @spec keys() :: [String.t()]
  def keys do
    for block <- read(bundle_path())["components"],
        key <- Translations.source_keys(Map.new(@asks, &{&1, block[to_string(&1)]})),
        uniq: true,
        do: key
  end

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
