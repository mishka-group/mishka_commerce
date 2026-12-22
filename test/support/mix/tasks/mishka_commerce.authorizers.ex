# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule Mix.Tasks.MishkaCommerce.Authorizers do
  @shortdoc "Fails on a resource, or an action of one, that no policy guards"

  @moduledoc """
  Reads the policies of every Ash resource of this application, listed in the domain or not, and fails
  when one is open or undecided:

      mix mishka_commerce.authorizers

    * a resource whose rows are kept and that has no policy authorizer, or no policy;
    * an action no policy is about: Ash refuses it to everybody, so either its policy was forgotten
      or its name says it is somebody else's (`MishkaCommerce.Resources.Checks.AdminAction`);
    * an admin's action without the store's fence, the rule on `site_id` a fragment of
      `MishkaCommerce.Resources.Fragments` brings. A generic action has no rows to filter, so there it is
      `MishkaCommerce.Resources.Checks.OwnStore`, which counts for no other type;
    * a bypass for anything but AshOban's jobs, and the reads another area's permission opens with the
      store's fence on them, as the stock's are to who keeps the products.

  A form-only resource, which keeps nothing, is left out. `mix ci` runs it. It writes no file, so it is
  a plain task and no Igniter one, and it lives in `test/support` with the rest of what only checks this
  repository.
  """

  use Mix.Task

  alias Ash.Policy.Check
  alias Ash.Resource.Info
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCommerce.Resources.Checks.{AdminAction, OwnStore}

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.config")
    {:ok, modules} = :application.get_key(:mishka_commerce, :modules)

    modules
    |> Enum.filter(&(Info.resource?(&1) and not test?(&1)))
    |> Enum.flat_map(&findings/1)
    |> report()
  end

  # The suite's own resources are open on purpose, to prove this check.
  defp test?(module), do: String.starts_with?(inspect(module), "MishkaCommerce.Test.")

  defp report([]), do: Mix.shell().info("Authorizers: every action is decided by a policy.")

  defp report(findings) do
    shell = Mix.shell()
    Enum.each(findings, &shell.error/1)
    Mix.raise("#{length(findings)} open or undecided action(s)")
  end

  @doc "What is open or undecided in `resource`, a sentence each."
  @spec findings(Ash.Resource.t()) :: [String.t()]
  def findings(resource) do
    policies = Ash.Policy.Info.policies(resource)

    cond do
      Info.data_layer(resource) == Ash.DataLayer.Simple ->
        []

      Ash.Policy.Authorizer not in Info.authorizers(resource) or policies == [] ->
        ["#{inspect(resource)} has no policy"]

      true ->
        {bypasses, rules} = Enum.split_with(policies, & &1.bypass?)
        opened(resource, bypasses) ++ undecided(resource, rules)
    end
  end

  defp opened(resource, bypasses) do
    for bypass <- bypasses,
        not job?(bypass),
        not looked_at?(bypass, resource),
        do: "#{inspect(resource)} has a bypass for people"
  end

  # Named reads, for the holder of a permission, of their own store.
  defp looked_at?(%{condition: [{Check.Action, opts}], policies: checks} = bypass, resource) do
    reads? = opts[:action] |> List.wrap() |> Enum.all?(&read?(Info.action(resource, &1)))

    permitted? =
      Enum.any?(checks, &match?(%{type: :forbid_unless, check_module: AccessPermissions}, &1))

    reads? and permitted? and fence?(bypass)
  end

  defp looked_at?(_bypass, _resource), do: false

  defp read?(nil), do: true
  defp read?(%{type: type}), do: type == :read

  defp job?(%{condition: condition}),
    do: Enum.any?(condition, &match?({AshOban.Checks.AshObanInteraction, _opts}, &1))

  defp undecided(resource, rules) do
    fenced? = Info.multitenancy_attribute(resource) == :site_id

    Enum.flat_map(Info.actions(resource), fn action ->
      about = Enum.filter(rules, &about?(&1, action))

      cond do
        about == [] ->
          ["#{inspect(resource)}.#{action.name} is decided by no policy"]

        fenced? and admins?(action) and not Enum.any?(about, &fence?(&1, action)) ->
          ["#{inspect(resource)}.#{action.name} is not kept to the actor's store"]

        true ->
          []
      end
    end)
  end

  defp about?(%{condition: condition}, action),
    do: condition |> List.wrap() |> Enum.all?(&holds?(&1, action))

  defp holds?({Check.Action, opts}, action), do: action.name in List.wrap(opts[:action])
  defp holds?({Check.ActionType, opts}, action), do: action.type in List.wrap(opts[:type])
  defp holds?({Check.Static, opts}, _action), do: opts[:result]
  defp holds?({AdminAction, _opts}, action), do: admins?(action)
  defp holds?(_who_the_actor_is, _action), do: true

  defp admins?(action), do: AdminAction.match?(nil, %{subject: %{action: action}}, [])

  defp fence?(%{policies: checks} = policy, %{type: :action}),
    do: fence?(policy) or Enum.any?(checks, &(&1.check_module == OwnStore))

  defp fence?(policy, _on_rows), do: fence?(policy)

  defp fence?(%{policies: checks}) do
    Enum.any?(checks, fn check ->
      check.check_module == Check.Expression and inspect(check.check_opts) =~ "site_id"
    end)
  end
end
