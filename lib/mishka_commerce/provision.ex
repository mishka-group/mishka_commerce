# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Provision do
  @moduledoc """
  Sets a site up as a store: the permission names, shared by every site, the store's profile
  (`MishkaCommerce.Store.StoreProfile`), the blocks of the shop (`MishkaCommerce.Storefront.Kit`), its pages
  (`MishkaCommerce.Storefront.Pages`) and its words, to translate in every language of the site
  (`MishkaCommerce.Storefront.Words`). It writes only what is missing, so a second run changes nothing, and nothing a
  person edited is written over.

  `MishkaCommerce.Hooks.Install` runs it when the installer is asked for Commerce, and
  `MishkaCommerce.Hooks.Doctor` when a store's profile went missing.

  Who may: a holder of `required/0` for a site they administer, a master for any. Without an actor it
  runs only while the CMS itself is being installed (`MishkaCmsCore.Install.installed?/0`). What it
  writes, it writes as the system, since a site's admin who may set the store up need not hold each
  permission of the shop; the event log still names the actor.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Install
  alias MishkaCmsCore.Install.Bootstrap
  alias MishkaCmsCore.Runtime.{ExtensionProvision, Site}
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Stock.Places
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Storefront.{Blocks, Feeds, Kit, Pages, Words}

  @required "admin:dashboard:runtime:site"

  @typedoc "What a run wrote. `store` is `:kept` when the site was a store already."
  @type report :: %{
          version: String.t() | nil,
          permissions: [String.t()],
          components: [String.t()],
          pages: [String.t()],
          snippets: [String.t()],
          renamed_pages: list(),
          skipped_pages: list(),
          store: :created | :kept,
          shop: String.t()
        }

  @doc "What Commerce ships to a site, in the shape of `t:MishkaCmsCore.Runtime.ExtensionProvision.manifest/0`."
  @spec manifest() :: ExtensionProvision.manifest()
  def manifest do
    %{
      app: :mishka_commerce,
      section: "commerce",
      permissions: Permissions.all(),
      bundle_path: Kit.bundle_path(),
      pages: &Pages.definitions/1
    }
  end

  @doc "The pages the shop starts with, as this version makes them, to hold those of the site against."
  @spec sample_pages(map() | String.t(), map() | nil) :: [map()]
  def sample_pages(site, actor), do: ExtensionProvision.pages(manifest(), site, actor)

  @doc "The permission a person needs to set a store up."
  @spec required() :: String.t()
  def required, do: @required

  @doc "Whether `actor` may set `site_id` up."
  @spec allowed?(map() | nil, String.t()) :: boolean()
  def allowed?(nil, _site_id), do: not Install.installed?()

  def allowed?(actor, site_id) do
    (AdminSite.master?(actor) or actor.site_id == site_id) and
      AccessPermissions.match?(actor, %{}, permissions: [@required])
  end

  @doc """
  The sites a master on All stores is asked to choose from, `{name, id}` each: every active one while no site is a
  store, and none after that. It runs as the system, since no store is there yet to have permissions in.
  """
  @spec offered(map()) :: [{String.t(), String.t()}]
  def offered(%{site_id: nil} = master) do
    if Ash.exists?(StoreProfile, action: :master_read, authorize?: false, actor: master),
      do: [],
      else: active_sites()
  end

  defp active_sites do
    Site
    |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
    |> Ash.Query.filter(active == true)
    |> Ash.Query.select([:id, :name])
    |> Ash.Query.sort(name: :asc)
    |> Ash.read!()
    |> Enum.map(&{&1.name, &1.id})
  end

  @doc """
  Gives the site what it is missing, and answers what was written. `opts` takes `:actor`, and `shop: false` for a store with no pages,
  blocks and words of the shop yet, which a later run brings; `answers`
  moves its pages, as `MishkaCmsCore.Runtime.ExtensionProvision.moved/2` takes them. Refused with a sentence for who may not, and with the plugin's
  when one refuses the store (`commerce:store:before_create`).
  """
  @spec ensure!(String.t(), map(), keyword()) :: {:ok, report()} | {:error, String.t()}
  def ensure!(site_id, answers \\ %{}, opts \\ []) when is_binary(site_id) do
    actor = opts[:actor]

    if allowed?(actor, site_id),
      do: written(site_id, answers, actor, Keyword.get(opts, :shop, true)),
      else:
        {:error, gettext("Setting the store up needs the permission {$name}.", name: @required)}
  end

  defp written(site_id, answers, actor, shop?) do
    with {:ok, store} <- ensure_profile(site_id, actor) do
      wrote = shipped(site_id, answers, shop?)
      about = %{version: version(), store: store, shop: Places.main(site_id).id}
      {:ok, Map.merge(wrote, about)}
    end
  end

  defp shipped(_site_id, _answers, false) do
    {:ok, %{created: created}} = Bootstrap.ensure_permissions(Permissions.all())
    none = Map.new([:components, :pages, :snippets, :renamed_pages, :skipped_pages], &{&1, []})
    Map.put(none, :permissions, Enum.map(created, & &1.name))
  end

  defp shipped(site_id, answers, true) do
    missing = %{manifest() | pages: &Pages.missing/1}
    shipped = ExtensionProvision.ensure!(missing, site_id, answers)
    brought = Blocks.ensure!(site_id)
    :ok = Words.ensure!(site_id)
    _feeds = Feeds.all(site_id)
    %{shipped | components: shipped.components ++ brought}
  end

  defp version do
    case Application.spec(:mishka_commerce, :vsn) do
      nil -> nil
      version -> to_string(version)
    end
  end

  defp ensure_profile(site_id, actor) do
    if Ash.exists?(StoreProfile, tenant: site_id, authorize?: false) do
      {:ok, :kept}
    else
      site = Ash.get!(Site, site_id, action: :master_get, authorize?: false)

      StoreProfile
      |> Ash.Changeset.for_create(:install, %{order_prefix: prefix(site.name)},
        tenant: site_id,
        actor: actor,
        authorize?: false
      )
      |> Ash.create()
      |> made()
    end
  end

  defp made({:ok, _profile}), do: {:ok, :created}

  defp made({:error, %Ash.Error.Invalid{errors: [%{fields: [:state], message: sentence}]}}),
    do: {:error, sentence}

  defp made({:error, error}), do: raise(Ash.Error.to_error_class(error))

  # The first letters and digits of the site's name, as its order numbers start: "KIL" of
  # "kiln-and-co". A site's name always has two (its own validation).
  defp prefix(name),
    do: name |> String.upcase() |> String.replace(~r/[^A-Z0-9]/, "") |> String.slice(0, 3)
end
