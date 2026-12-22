# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.PlainMessagesTest do
  @moduledoc "No form of Commerce answers a person with the name of an attribute in code (`legal_name`)."

  use MishkaCommerce.DataCase, async: true

  alias MishkaCommerce.Test
  alias MishkaGervaz.{Errors, Helpers}
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo

  @saves [:create, :update, :master_create, :master_update, :ask, :choose]

  test "an empty form and one of nonsense are refused in words" do
    store = Test.store()
    actor = Test.actor(store, :master)

    messages =
      for resource <- Ash.Domain.Info.resources(MishkaCommerce),
          MishkaGervaz.Resource in Spark.extensions(resource),
          FormInfo.fields(resource) != [],
          %{type: type, name: name} when type in [:create, :update] <-
            Ash.Resource.Info.actions(resource),
          name in @saves,
          params <- [nothing(resource, name), nonsense(resource, name)],
          message <- refused(resource, type, name, params, store, actor),
          do: {resource, name, message}

    assert messages != []

    for {_resource, _action, message} = said <- messages,
        do: refute(message =~ ~r/[a-z]_[a-z]|%\{/, inspect(said))
  end

  defp nothing(resource, action), do: Map.new(accepted(resource, action), &{to_string(&1), ""})

  defp nonsense(resource, action),
    do: Map.new(accepted(resource, action), &{to_string(&1), String.duplicate("?", 300)})

  defp accepted(resource, action), do: Ash.Resource.Info.action(resource, action).accept

  defp refused(resource, type, action, params, store, actor) do
    opts = [actor: actor, tenant: store.site.id, params: params]

    resource
    |> opened(type, action, store, opts)
    |> AshPhoenix.Form.validate(params)
    |> AshPhoenix.Form.errors(format: :raw)
    |> Enum.map(fn {field, {message, vars}} ->
      message |> Errors.translate_error(vars) |> Errors.label_message(Helpers.humanize(field))
    end)
  end

  defp opened(resource, :create, action, _store, opts),
    do: AshPhoenix.Form.for_create(resource, action, opts)

  defp opened(resource, :update, action, store, opts) do
    resource
    |> struct(id: Ash.UUID.generate(), site_id: store.site.id)
    |> AshPhoenix.Form.for_update(action, opts)
  end
end
