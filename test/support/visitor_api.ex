# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.VisitorApi do
  @moduledoc "The visitor's reads of the catalogue as JSON:API routes, to test the parameters a visitor sends."

  use Ash.Domain, extensions: [AshJsonApi.Domain], validate_config_inclusion?: false

  json_api do
    routes do
      base_route "/products", MishkaCommerce.Catalogue.Product do
        index :public_read
      end

      base_route "/variants", MishkaCommerce.Catalogue.Variant do
        index :public_read
      end
    end
  end

  resources do
    resource MishkaCommerce.Catalogue.Product
    resource MishkaCommerce.Catalogue.Variant
  end

  defmodule Router do
    @moduledoc "Serves `MishkaCommerce.Test.VisitorApi`."

    use AshJsonApi.Router, domains: [MishkaCommerce.Test.VisitorApi]
  end

  @doc "What a visitor of the site `site_id` is answered at `path`: the status and the text."
  @spec answer(String.t(), String.t()) :: {non_neg_integer(), String.t()}
  def answer(site_id, path) do
    conn =
      :get
      |> Plug.Test.conn(URI.encode(path))
      |> Plug.Conn.put_req_header("accept", "application/vnd.api+json")
      |> Ash.PlugHelpers.set_tenant(site_id)
      |> __MODULE__.Router.call(__MODULE__.Router.init([]))

    {conn.status, conn.resp_body}
  end
end
