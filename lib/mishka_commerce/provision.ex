# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Provision do
  @moduledoc """
  Sets a site up as a store: the permission names, shared by every site, and the store's profile
  (`MishkaCommerce.Store.StoreProfile`). It writes only what is missing, so a second run changes
  nothing. The shop's components and pages join it with the storefront.

  `MishkaCommerce.Hooks.Install` runs it when the installer is asked for Commerce, and
  `MishkaCommerce.Hooks.Doctor` when a store's profile went missing.

  Who may: a holder of `required/0` for a site they administer, a master for any. Without an actor it
  runs only while the CMS itself is being installed (`MishkaCmsCore.Install.installed?/0`). What it
  writes, it writes as the system, since a site's admin who may set the store up need not hold each
  permission of the shop; the event log still names the actor.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.AdminSite
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Install
  alias MishkaCmsCore.Install.Bootstrap
  alias MishkaCmsCore.Runtime.Site
  alias MishkaCommerce.Permissions
  alias MishkaCommerce.Stock.Places
  alias MishkaCommerce.Store.StoreProfile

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
  @spec manifest() :: %{app: atom(), section: String.t(), permissions: [{String.t(), String.t()}]}
  def manifest, do: %{app: :mishka_commerce, section: "commerce", permissions: Permissions.all()}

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
  Gives the site what it is missing, and answers what was written. `opts` takes `:actor`; `_answers`
  is what the installer asked, nothing yet. Refused with a sentence for who may not.
  """
  @spec ensure!(String.t(), map(), keyword()) :: {:ok, report()} | {:error, String.t()}
  def ensure!(site_id, _answers \\ %{}, opts \\ []) when is_binary(site_id) do
    actor = opts[:actor]

    case allowed?(actor, site_id) do
      true ->
        {:ok, written(site_id, actor)}

      false ->
        {:error, gettext("Setting the store up needs the permission {$name}.", name: @required)}
    end
  end

  defp written(site_id, actor) do
    {:ok, %{created: created}} = Bootstrap.ensure_permissions(Permissions.all())

    %{
      version: version(),
      permissions: Enum.map(created, & &1.name),
      components: [],
      pages: [],
      snippets: [],
      renamed_pages: [],
      skipped_pages: [],
      store: ensure_profile!(site_id, actor),
      shop: Places.main(site_id).id
    }
  end

  defp version do
    case Application.spec(:mishka_commerce, :vsn) do
      nil -> nil
      version -> to_string(version)
    end
  end

  defp ensure_profile!(site_id, actor) do
    case Ash.exists?(StoreProfile, tenant: site_id, authorize?: false) do
      true ->
        :kept

      false ->
        site = Ash.get!(Site, site_id, action: :master_get, authorize?: false)

        StoreProfile
        |> Ash.Changeset.for_create(:install, %{order_prefix: prefix(site.name)},
          tenant: site_id,
          actor: actor,
          authorize?: false
        )
        |> Ash.create!()

        :created
    end
  end

  # The first letters and digits of the site's name, as its order numbers start: "KIL" of
  # "kiln-and-co". A site's name always has two (its own validation).
  defp prefix(name),
    do: name |> String.upcase() |> String.replace(~r/[^A-Z0-9]/, "") |> String.slice(0, 3)
end
