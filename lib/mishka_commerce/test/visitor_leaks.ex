# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.VisitorLeaks do
  @moduledoc """
  What a visitor could learn of a resource without being shown it. A filter or a sort on a hidden field
  answers with its value, one question at a time, and Ash holds neither to the field policies of a
  resource it reaches through a relationship.

      test "no resource tells a visitor what is hidden" do
        resources = Ash.Domain.Info.resources(MyShop)
        assert VisitorLeaks.findings(resources, %{{MyShop.Gift, :parts_count} => "shown with each gift"}) == []
      end

  A read is for people outside when its name starts with `public_` or `my_`
  (`MishkaCommerce.Resources.Checks.AdminAction`). A field is hidden when it is `sensitive?`, or a field
  policy does not give it to everybody. Looked at is every resource with such a read, and each one a
  filter or a sort can reach from there. It finds:

    * a public relationship to a resource with hidden fields that can be filtered or sorted through;
    * a hidden attribute, calculation or aggregate that can be filtered or sorted on;
    * a public attribute that a read for people outside leaves out of its `select` and no field policy
      hides: a select narrows what is sent, and refuses nothing;
    * a public aggregate over rows that are not read by a read for people outside.

  It reads declarations. The expression of a calculation is not looked into: one that is made of a
  hidden field is private, or under a field policy itself.
  """

  alias Ash.Policy.Check.Static
  alias Ash.Policy.Info, as: Policies
  alias Ash.Resource.Info
  alias Ash.Resource.Preparation.Build
  alias MishkaCommerce.Resources.Checks.AdminAction

  @typedoc "A field or a relationship of a resource, by name."
  @type place :: {Ash.Resource.t(), atom()}

  @doc "What leaks, a sentence each, but the places `allowed` names with their reason."
  @spec findings([Ash.Resource.t()], %{place() => String.t()}) :: [String.t()]
  def findings(resources, allowed \\ %{}) do
    for resource <- reached(resources),
        {name, sentence} <- leaks(resource),
        not is_map_key(allowed, {resource, name}),
        do: "#{inspect(resource)}.#{name} #{sentence}"
  end

  @doc "The resources among `resources` that a visitor's filter or sort can reach."
  @spec reached([Ash.Resource.t()]) :: [Ash.Resource.t()]
  def reached(resources) do
    resources |> Enum.filter(&(outside_reads(&1) != [])) |> reach(resources, [])
  end

  defp reach([], _resources, seen), do: Enum.reverse(seen)

  defp reach([resource | rest], resources, seen) do
    case resource in seen do
      true ->
        reach(rest, resources, seen)

      false ->
        next = for %{destination: to} <- open_relationships(resource), to in resources, do: to
        reach(rest ++ next, resources, [resource | seen])
    end
  end

  @doc "The public fields of `resource` that a visitor is not shown."
  @spec hidden(Ash.Resource.t()) :: [atom()]
  def hidden(resource) do
    for field <- Info.public_fields(resource),
        not relationship?(field),
        Map.get(field, :sensitive?, false) or kept_back?(resource, field.name),
        do: field.name
  end

  defp relationship?(field), do: is_map_key(field, :cardinality)

  defp kept_back?(resource, name) do
    resource
    |> Policies.field_policies_for_field(name)
    |> List.wrap()
    |> Enum.any?(&(not match?([%{check_module: Static, type: :authorize_if} | _], &1.policies)))
  end

  defp leaks(resource) do
    hidden = hidden(resource)

    through(resource) ++
      asked(resource, hidden) ++ left_out(resource, hidden) ++ counted(resource, hidden)
  end

  defp through(resource) do
    for %{name: name, destination: to} <- open_relationships(resource), hidden(to) != [] do
      {name, "can be filtered or sorted through, to the hidden fields of #{inspect(to)}"}
    end
  end

  defp open_relationships(resource),
    do: resource |> Info.public_relationships() |> Enum.filter(&open?/1)

  defp asked(resource, hidden) do
    for name <- hidden,
        open?(Info.public_field(resource, name)),
        do: {name, "is hidden, and can be filtered or sorted on"}
  end

  defp open?(field), do: field.filterable? != false or field.sortable? != false

  defp left_out(resource, hidden) do
    public = for %{name: name, primary_key?: false} <- Info.public_attributes(resource), do: name

    for read <- outside_reads(resource),
        {Build, opts} <- Enum.map(read.preparations, &Map.get(&1, :preparation)),
        select = opts[:options][:select],
        name <- (public -- hidden) -- select,
        uniq: true,
        do: {name, "is left out of a visitor's read by its select alone"}
  end

  defp counted(resource, hidden) do
    for %{name: name, relationship_path: path} <- Info.public_aggregates(resource),
        name not in hidden,
        not Enum.all?(steps(resource, path), &outside?/1),
        do: {name, "is counted over rows a visitor may not read"}
  end

  defp steps(_resource, []), do: []

  defp steps(resource, [name | rest]) do
    %{destination: to, read_action: read} = Info.relationship(resource, name)
    [read || Info.primary_action!(to, :read).name | steps(to, rest)]
  end

  defp outside_reads(resource),
    do: for(%{type: :read, name: name} = read <- Info.actions(resource), outside?(name), do: read)

  defp outside?(name) do
    not AdminAction.match?(nil, %{subject: %{action: %{name: name}}}, []) and
      not String.starts_with?(Atom.to_string(name), "system_")
  end
end
