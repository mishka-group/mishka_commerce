# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.VisitorPage do
  @moduledoc """
  A page of a site in a test, open in a visitor's browser: the page module the CMS compiles, drawn over a socket by a stand-in for the
  host's runtime LiveView. It names the site for the process, reads the page's source by `MishkaCmsCore.Runtime.PageSource`, and hands the
  template what the host does, and nothing else.

  A compiled page is a module of the whole node, so a test that opens one is `async: false`.
  """

  use Phoenix.LiveView

  import MishkaCommerce.Test.World
  import Phoenix.LiveViewTest, only: [live_isolated: 3]

  require Phoenix.LiveViewTest

  alias MishkaCmsCore.Runtime.Compilers.Helpers
  alias MishkaCmsCore.Runtime.Handlers.ModuleCompilerHandler
  alias MishkaCmsCore.Runtime.{Languages, Page, PageSource, Translations}

  @endpoint MishkaCommerce.TestEndpoint

  @doc "Writes a page of the current store with `template`, and compiles it as the first visit does."
  @spec written(map(), String.t(), map()) :: struct()
  def written(world, template, extra \\ %{}) do
    site_id = site_id(world)
    name = "visitor-page-#{System.unique_integer([:positive])}"

    Ash.create!(
      Page,
      %{
        site_id: site_id,
        name: name,
        title: "A page",
        path: "/" <> name,
        template: template,
        extra: extra,
        format: :heex,
        active: true
      },
      action: :master_create,
      authorize?: false
    )
  end

  @doc """
  Opens `page` as a visitor, the one `opts[:visitor_key]` tells from the others and the one `opts[:user]` is signed in as, at the address
  `opts[:params]`, and answers `{:ok, view, html}`.
  """
  @spec open(map(), struct(), keyword()) :: {:ok, struct(), String.t()} | {:error, term()}
  def open(world, page, opts \\ []) do
    site = store(world).site
    module = Helpers.module_name(page.id, site.name, "Page")

    {:ok, ^module} =
      ModuleCompilerHandler.compile_or_return_module(module, page.path, site.name, site.id)

    live_isolated(Phoenix.ConnTest.build_conn(), __MODULE__,
      session: %{
        "page_module" => module,
        "site_id" => site.id,
        "extra" => page.extra || %{},
        "params" => opts[:params] || %{},
        "language" => opts[:language],
        "visitor_key" => opts[:visitor_key],
        "current_user" => opts[:user]
      }
    )
  end

  @impl true
  def mount(_params, %{"page_module" => module, "site_id" => site_id} = session, socket) do
    :ok = Translations.put_site(site_id)
    language = session["language"] || Languages.primary(site_id)
    Languages.speak(language)
    information = module.__page_information__()

    of_page = %{
      page_module: module,
      page: Map.put(information.page, :language, language),
      extra: session["extra"],
      query_params: Map.put_new(session["params"], "lang", language),
      current_user: session["current_user"],
      visitor_key: session["visitor_key"]
    }

    new_socket = socket |> assign(Map.merge(information, of_page)) |> PageSource.assign_source()
    {:ok, new_socket}
  end

  @impl true
  def render(assigns), do: assigns.page_module.render(assigns)
end
