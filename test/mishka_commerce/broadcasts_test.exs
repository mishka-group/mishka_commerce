# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.BroadcastsTest do
  @moduledoc """
  Nothing of a record leaves by PubSub but its id and its store: whoever listens reads the row again as themselves. A resource with a
  sensitive attribute, or one that shows a secret once in its metadata, has no other way out than `MishkaCommerce.Topics`.

  The event log alone is published whole, since the CMS draws its feed of activity from the message. No secret is written into an event
  (`MishkaCommerce.Resources.Changes.EventSecrets`), so none is in the message.
  """

  use MishkaCommerce.Test.Case, async: true

  alias Ash.Notifier.Notification
  alias Ash.Notifier.PubSub
  alias Ash.Resource.Info
  alias MishkaCommerce.{EventLog, TestEndpoint, TestHosts, Topics}

  @secret "never-to-be-heard"

  defp published do
    for resource <- Ash.Domain.Info.resources(MishkaCommerce),
        PubSub in Info.notifiers(resource),
        resource != EventLog,
        do: resource
  end

  test "every resource publishes through the one door" do
    assert [_ | _] = published()

    for resource <- published(),
        do: assert({resource, PubSub.Info.module(resource)} == {resource, Topics})
  end

  test "a record with a sensitive attribute and a secret in its metadata is told by its id alone" do
    sensitive =
      for resource <- published(),
          names = for(%{sensitive?: true, name: name} <- Info.attributes(resource), do: name),
          names != [],
          do: {resource, names}

    assert length(sensitive) > 5

    for {resource, names} <- sensitive do
      topic = "commerce:test:#{Ash.UUID.generate()}"
      TestEndpoint.subscribe(topic)

      record =
        resource
        |> struct(Map.new(names, &{&1, @secret}))
        |> struct(id: "the-id", site_id: "the-store")
        |> Ash.Resource.put_metadata(:plaintext_secret, @secret)

      Topics.broadcast(topic, "create", %Notification{
        resource: resource,
        data: record,
        changeset: %{attributes: @secret},
        metadata: %{kept: @secret}
      })

      assert_received %Phoenix.Socket.Broadcast{payload: heard}
      assert %{id: "the-id", site_id: "the-store"} = heard.data
      refute shown(heard) =~ @secret, "#{inspect(resource)} broadcasts more than its id"
    end
  end

  test "neither a new key nor a new signing secret is ever broadcast" do
    TestEndpoint.subscribe("commerce:api_key:created")
    TestEndpoint.subscribe("commerce:webhook:created")

    world =
      world()
      |> store(:plain)
      |> person(:owner)
      |> act(
        "makes a key",
        &MishkaCommerce.make_api_key(%{name: "Till", rights: ["orders:read"]}, as(&1)),
        keep: :key
      )
      |> act(
        "adds a webhook",
        &MishkaCommerce.add_webhook(
          %{secret_url: "https://#{TestHosts.new()}/in", events: ["order.paid"]},
          as(&1)
        ),
        keep: :hook
      )

    [key, hook] = [thing(world, :key), thing(world, :hook)]

    assert_own(key.id, key.__metadata__.plaintext_api_key)
    assert_own(hook.id, hook.__metadata__.plaintext_secret)
  end

  defp assert_own(id, secret) do
    assert_receive %Phoenix.Socket.Broadcast{payload: %{data: %{id: ^id}} = heard}
    refute shown(heard) =~ secret
  end

  defp shown(heard),
    do: inspect(heard, structs: false, limit: :infinity, printable_limit: :infinity)
end
