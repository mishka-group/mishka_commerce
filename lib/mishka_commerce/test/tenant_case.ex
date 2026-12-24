# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.TenantCase do
  @moduledoc """
  The tenant test: that no resource of a domain gives one store another store's rows.

      defmodule MyShop.TenantTest do
        use MishkaCommerce.Test.TenantCase, domain: MyShop

        @impl true
        def row(MyShop.Gift, %{site: site}), do: create_gift!(site)
      end

  The test module gives a row of every resource, in the store it is handed. A new resource without a
  clause fails the test by its name, so none is left out. `except:` lists the resources that belong
  to no store, each with a test of its own.

  For each resource, with the whole shop's permission in one of two stores:

    * it is kept by `site_id` and never global;
    * a read with no store is refused; one of the own store has its row and not the other's, by
      list, by count and by id;
    * a read, a create, an update and a destroy naming the other store are refused;
    * a master reads both stores with `:master_read`, which a store's admin may not.
  """

  use ExUnit.CaseTemplate

  alias Ash.Resource.Info
  alias MishkaCommerce.Test

  @everything ["admin:dashboard:commerce:*"]

  @doc "A row of `resource` in `store`, made as its area makes one."
  @callback row(resource :: Ash.Resource.t(), store :: Test.store()) :: Ash.Resource.Record.t()

  using opts do
    quote do
      @behaviour MishkaCommerce.Test.TenantCase

      setup tags do
        MishkaCmsCore.DataCase.setup_sandbox(tags)
      end

      for resource <- MishkaCommerce.Test.TenantCase.resources(unquote(opts)) do
        @tag resource: resource
        test "no store reads or changes another store's rows of #{inspect(resource)}", %{
          resource: resource
        } do
          MishkaCommerce.Test.TenantCase.kept_apart!(__MODULE__, resource)
        end
      end
    end
  end

  @doc false
  def kept_apart!(test, resource) do
    own = Test.store()
    other = Test.store()

    people = %{
      own: own,
      other: other,
      admin: Test.actor(own, @everything),
      master: Test.actor(own, :master)
    }

    assert {Info.multitenancy_attribute(resource), Info.multitenancy_global?(resource)} ==
             {:site_id, false},
           "#{inspect(resource)} is not kept by site_id"

    rows = %{own: test.row(resource, own), other: test.row(resource, other)}
    reads!(resource, rows, people)
    writes!(resource, rows, people)
    master!(resource, rows, people)
  end

  @doc false
  def resources(opts) do
    except = Keyword.get(opts, :except, [])

    opts
    |> Keyword.fetch!(:domain)
    |> Ash.Domain.Info.resources()
    |> Enum.filter(&(Info.data_layer(&1) == AshPostgres.DataLayer and &1 not in except))
  end

  defp reads!(resource, rows, %{own: own, other: other, admin: admin}) do
    name = inspect(resource)
    assert {:error, _no_store} = Ash.read(resource, actor: admin), "#{name} is read with no store"

    ids = ids(resource, actor: admin, tenant: own.site.id)
    assert key(rows.own) in ids, "#{name}: a store's admin does not see its own row"
    refute key(rows.other) in ids, "#{name}: a store's admin sees another store's row"
    assert Ash.count!(resource, actor: admin, tenant: own.site.id) == length(ids)

    assert {:error, _not_found} =
             Ash.get(resource, key(rows.other), actor: admin, tenant: own.site.id)

    assert elsewhere(resource, actor: admin, tenant: other.site.id) == [],
           "#{name}: a store's admin reads another store by naming it"
  end

  defp elsewhere(resource, opts) do
    case Ash.read(resource, opts) do
      {:ok, rows} -> rows |> List.wrap() |> Enum.flat_map(&results/1)
      {:error, _refused} -> []
    end
  end

  defp results(%{results: rows}), do: rows
  defp results(row), do: [row]

  defp ids(resource, opts),
    do:
      resource |> Ash.read!(opts) |> List.wrap() |> Enum.flat_map(&results/1) |> Enum.map(&key/1)

  defp key(%{id: id}), do: id
  defp key(%resource{} = row), do: Map.take(row, Info.primary_key(resource))

  # An action for a visitor or a buyer has rules of its own, and the area's tests prove them.
  defp writes!(resource, rows, %{other: other, admin: admin}) do
    opts = [tenant: other.site.id, maybe_is: false]

    for %{type: type, name: name} <- Info.actions(resource), admins?(name) do
      subject =
        case type do
          type when type in [:update, :destroy] -> {rows.other, name}
          _others -> {resource, name}
        end

      if type != :read do
        refute Ash.can?(subject, admin, opts),
               "#{inspect(resource)}.#{name}: a store's admin may run it on another store"
      end
    end
  end

  defp admins?(name) do
    MishkaCommerce.Resources.Checks.AdminAction.match?(
      nil,
      %{subject: %{action: %{name: name}}},
      []
    )
  end

  defp master!(resource, rows, %{own: own, admin: admin, master: master}) do
    ids = ids(resource, action: :master_read, actor: master)

    assert key(rows.own) in ids and key(rows.other) in ids,
           "#{inspect(resource)}: a master does not see every store's rows"

    assert elsewhere(resource, action: :master_read, actor: admin, tenant: own.site.id) == [],
           "#{inspect(resource)}: a store's admin may use :master_read"
  end
end
