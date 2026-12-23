# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.VisitorLeaksTest do
  use MishkaCommerce.Test.Case, async: true

  import MishkaCommerce.Test.Catalogue
  import Plug.Test, only: [conn: 2]

  alias Ash.Resource.Info
  alias MishkaCommerce.Catalogue.{Product, Variant}
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Test.{LeakyResource, VisitorApi, VisitorLeaks}

  # A leak that is none, with why.
  @allowed %{
    {Product, :price_from} =>
      "of the variants on sale alone, which a visitor reads with their price",
    {Product, :price_to} =>
      "of the variants on sale alone, which a visitor reads with their price",
    {Product, :is_set} => "whether it has parts, which a visitor reads"
  }

  setup_all do
    {:ok, modules} = :application.get_key(:mishka_commerce, :modules)

    of_any_domain =
      for module <- modules,
          Info.resource?(module),
          not String.starts_with?(inspect(module), "MishkaCommerce.Test."),
          do: module

    %{resources: of_any_domain}
  end

  test "no resource of any domain tells a visitor what is hidden", %{resources: resources} do
    assert VisitorLeaks.findings(resources, @allowed) == []

    # The exceptions are all still needed, and the walk reaches what visitors read.
    assert length(VisitorLeaks.findings(resources)) == map_size(@allowed)
    assert [Product, Variant, StoreProfile] -- VisitorLeaks.reached(resources) == []
  end

  test "a planted resource is found with each of its leaks, and nothing of what is right" do
    name = inspect(LeakyResource)

    assert Enum.sort(VisitorLeaks.findings([LeakyResource])) == [
             "#{name}.children_count is counted over rows a visitor may not read",
             "#{name}.cost is hidden, and can be filtered or sorted on",
             "#{name}.note is left out of a visitor's read by its select alone",
             "#{name}.parent can be filtered or sorted through, to the hidden fields of #{name}",
             "#{name}.token is hidden, and can be filtered or sorted on"
           ]
  end

  describe "a visitor who filters or sorts on what is hidden is refused" do
    setup do
      hidden = [%{price_minor: 2000, cost_minor: 700, low_from: 3}]
      world = world() |> store(:kiln) |> live(:mug, tags: ["secret"], variants: hidden)
      world = world |> live(:box, parts: [mug: 1]) |> person(:owner)

      world =
        act(world, "chooses", fn world ->
          save(world, :box, %{content: %{related: [%{related_product_id: thing(world, :mug).id}]}})
        end)

      %{world: person(world, :visitor)}
    end

    test "directly and through every relationship, three deep", %{
      world: world,
      resources: resources
    } do
      asked =
        for resource <- VisitorLeaks.reached(resources),
            read <- outside(resource),
            {path, to} <- paths(resource, 3),
            field <- VisitorLeaks.hidden(to) do
          filter = Enum.reduce(Enum.reverse([field | path]), %{is_nil: false}, &%{&1 => &2})
          sort = Enum.join(path ++ [field], ".")
          query = Ash.Query.for_read(resource, read, %{}, as(world))

          assert refused?(Ash.Query.filter_input(query, filter)),
                 "#{inspect(resource)}.#{read} answers a filter on #{sort}"

          assert refused?(Ash.Query.sort_input(query, sort)),
                 "#{inspect(resource)}.#{read} answers a sort on #{sort}"

          {resource, sort}
        end

      for place <- [
            {Variant, "cost_minor"},
            {Variant, "low_from"},
            {Variant, "public_product.tags"},
            {Product, "tags"},
            {Product, "kind_data"},
            {Product, "public_variants.cost_minor"},
            {Product, "public_parts.public_part_variant.cost_minor"},
            {Product, "public_related.public_related_product.tags"}
          ],
          do: assert(place in asked)
    end

    @tag :capture_log
    test "with JSON:API parameters", %{world: world} do
      mug = thing(world, :mug).id
      assert {200, %{"data" => products}} = get(world, "/products?filter[id]=#{mug}&sort=-status")
      assert [%{"id" => ^mug}] = products

      for {path, places} <- [
            {"/products",
             ~w(tags kind_data draft_step public_variants.cost_minor variants.cost_minor
                public_related.public_related_product.tags)},
            {"/variants", ~w(cost_minor low_from kind_data public_product.tags product.tags)}
          ],
          place <- places do
        inside = place |> String.split(".") |> Enum.map_join(&"[#{&1}]")

        for query <- ["filter#{inside}[is_nil]=false", "sort=#{place}", "sort=-#{place}"] do
          assert {400, %{"errors" => [_error | _]}} = get(world, "#{path}?#{query}"), query
        end
      end
    end
  end

  defp outside(resource) do
    for %{type: :read, get?: false, arguments: [], name: name} <- Info.actions(resource),
        String.starts_with?(Atom.to_string(name), "public_"),
        do: name
  end

  defp paths(resource, 0), do: [{[], resource}]

  defp paths(resource, deeper) do
    further =
      for %{name: name, destination: to} <- Info.relationships(resource),
          Info.domain(to) == Info.domain(resource),
          {path, last} <- paths(to, deeper - 1),
          do: {[name | path], last}

    [{[], resource} | further]
  end

  defp refused?(query), do: match?({:error, %Ash.Error.Invalid{}}, Ash.read(query))

  defp get(world, path) do
    conn =
      :get
      |> conn(URI.encode(path))
      |> Plug.Conn.put_req_header("accept", "application/vnd.api+json")
      |> Ash.PlugHelpers.set_tenant(site_id(world))
      |> VisitorApi.Router.call(VisitorApi.Router.init([]))

    {conn.status, Jason.decode!(conn.resp_body)}
  end
end
