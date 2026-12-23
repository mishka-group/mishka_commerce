# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FeedControllerTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import Plug.Conn, only: [get_resp_header: 2, put_req_header: 3]

  alias MishkaCommerce.Storefront.Feeds
  alias MishkaCommerce.Test

  @moduletag :store
  @path "/commerce/feed/plain"

  setup do
    %{guest: MishkaCmsCore.Test.Admin.build_conn_for_host()}
  end

  defp build(site) do
    [{_plugin, feed}] = Feeds.all(site.id)

    feed
    |> Ash.Changeset.for_update(:system_build, %{}, tenant: site.id, authorize?: false)
    |> Ash.update!()
  end

  test "anybody reads the feed, and who has it already is sent nothing", %{
    guest: guest,
    site: site
  } do
    assert guest |> get(@path) |> response(404)
    build(site)

    conn = get(guest, @path)
    assert response(conn, 200) =~ "<rss"
    assert ["application/rss+xml" <> _charset] = get_resp_header(conn, "content-type")
    assert ["default-src 'none'; sandbox"] = get_resp_header(conn, "content-security-policy")
    [tag] = get_resp_header(conn, "etag")

    assert guest |> put_req_header("if-none-match", tag) |> get(@path) |> response(304) == ""
    assert guest |> get("/commerce/feed/nothing") |> response(404)
  end

  test "a feed that is off is not there", %{guest: guest, site: site, store: store} do
    build(site)
    Test.put!(store, "commerce.storefront.feeds_off", ["plain"])
    assert guest |> get(@path) |> response(404)
  end
end
