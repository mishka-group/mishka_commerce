# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.TestRouter do
  @moduledoc """
  The routes this extension's suite drives: its admin pages behind the CMS's own entry gate (anything
  held under `admin:dashboard`), and its webhooks with no sign-in and no CSRF check,
  mirroring the scopes the CMS mounts them in (`docs/agents/extension-wiring.md`), with the formats a route says it
  answers read by the CMS's own plug (`MishkaCmsCore.ExtensionRouter.route_accepts/2`).
  """

  use Phoenix.Router

  import Phoenix.LiveView.Router
  use AshAuthentication.Phoenix.Router

  import MishkaCmsCore.ExtensionRouter
  import MishkaCmsCore.Runtime.Plugs.SiteLookupPlug, only: [confirm_tenant: 2]

  pipeline :browser do
    plug(:route_accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {MishkaCommerce.TestLayouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
    plug(MishkaCmsCore.Runtime.Plugs.SiteLookupPlug)
    plug(:load_from_session)
    plug(:confirm_tenant)
    plug(:set_actor, :user)
  end

  scope "/admin/dashboard" do
    pipe_through [:browser]

    ash_authentication_live_session :test_authenticated_routes,
      on_mount: [
        {MishkaCmsCore.LiveUserAuth, :live_user_required},
        {MishkaCmsCore.LiveUserAuth, {:require_permission, [{:under, "admin:dashboard"}]}}
      ] do
      extension_routes(:admin)
      live("/commerce-pieces/tables", MishkaCommerceWeb.Pieces.Tables)
      live("/commerce-pieces/forms", MishkaCommerce.Samples.FormsPage)
    end
  end

  scope "/" do
    pipe_through [:browser]

    extension_routes(:public)
  end

  pipeline :extension_api do
    plug(:route_accepts, ["json"])
    plug(:fetch_session)
    plug(MishkaCmsCore.Runtime.Plugs.SiteLookupPlug)
  end

  scope "/" do
    pipe_through [:extension_api]

    extension_routes(:api)
  end
end
