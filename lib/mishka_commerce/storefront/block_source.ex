# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Storefront.BlockSource do
  @moduledoc """
  Makes a component of the CMS out of what is written of a block: those of Commerce, when its kit is built
  (`mix mishka_commerce.kit.build`), and those of plugins (`MishkaCommerce.Plugin.Block`).

  What can be read off the template is: the blocks it draws are its `dependencies`, and `site_id` and `site_name` are there for
  one that calls them.
  """

  @visitor [
    %{
      "name" => "language",
      "type" => "string",
      "default" => "",
      "doc" =>
        "The language to speak. A page hands over its own; left empty, the main one of the shop."
    },
    %{
      "name" => "params",
      "type" => "any",
      "default" => %{},
      "doc" => "What the address asks, as the page has it in @query_params."
    },
    %{
      "name" => "current_user",
      "type" => "any",
      "default" => nil,
      "doc" => "Who is signed in. Everything is read as them, and as a guest without one."
    },
    %{
      "name" => "page_source",
      "type" => "any",
      "default" => nil,
      "doc" => "What the page read already, so the block does not read it again."
    }
  ]

  @buyer [
    %{
      "name" => "visitor_key",
      "type" => "any",
      "default" => nil,
      "doc" => "What tells this visitor from another, as the page has it in @visitor_key."
    },
    %{
      "name" => "client_request",
      "type" => "any",
      "default" => nil,
      "doc" => "Where the visitor connects from, as the page has it in @client_request."
    },
    %{
      "name" => "shown",
      "type" => "any",
      "default" => nil,
      "doc" =>
        "The cart as it is, MishkaCommerce.Carts.Shown. The blocks of the cart hand it to each other."
    }
  ]

  @shared [
    %{
      "name" => "site_id",
      "args" => "",
      "code" => "__MODULE__.__component_information__([:private, :site_id])"
    },
    %{
      "name" => "site_name",
      "args" => "",
      "code" => "__MODULE__.__component_information__([:private, :site])"
    }
  ]

  @doc "The attributes every block that asks the shop has."
  @spec visitor_attrs() :: [map()]
  def visitor_attrs, do: @visitor

  @doc "The attributes a block of the cart has besides."
  @spec buyer_attrs() :: [map()]
  def buyer_attrs, do: @buyer

  @doc "The component of `source`, whose keys are text, as part of the kit `kit`."
  @spec component(map(), String.t()) :: map()
  def component(%{"name" => name, "template" => template} = source, kit) do
    attrs = Map.get(source, "attrs", [])
    attrs = if source["visitor"], do: attrs ++ @visitor, else: attrs
    attrs = if source["buyer"], do: attrs ++ @buyer, else: attrs
    helpers = Map.get(source, "helpers", [])

    %{
      "name" => name,
      "description" => source["description"],
      "type" => source["type"] || "general",
      "format" => "heex",
      "stateful" => source["stateful"] == true,
      "active" => true,
      "precompile" => false,
      "required" => false,
      "priority" => 0,
      "template" => template,
      "body" => nil,
      "attrs" =>
        Enum.map(attrs, &attr/1) ++ [%{"name" => "rest", "type" => "global", "opts" => %{}}],
      "slots" => source |> Map.get("slots", []) |> Enum.map(&slot/1),
      "helpers" => shared(template, helpers) ++ helpers,
      "permissions" => [],
      "dependencies" => dependencies(template),
      "examples" => [],
      "extra" => %{"icon" => source["icon"], "ui_kit" => kit},
      "site_id" => nil
    }
  end

  @doc "The blocks a template draws, by their names."
  @spec dependencies(String.t()) :: [String.t()]
  def dependencies(template) do
    ~r/component_name="([^"]+)"/
    |> Regex.scan(template, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp attr(%{"name" => name, "type" => type} = attr) do
    opts = Map.take(attr, ["default", "doc"])
    opts = if attr["values"], do: Map.put(opts, "values", attr["values"]), else: opts
    %{"name" => name, "type" => type, "opts" => opts}
  end

  defp slot(%{"name" => name, "doc" => doc}), do: %{"name" => name, "opts" => %{"doc" => doc}}

  defp shared(template, helpers) do
    code = Enum.map_join([template | Enum.map(helpers, & &1["code"])], "\n", & &1)
    Enum.filter(@shared, &String.contains?(code, &1["name"] <> "()"))
  end
end
