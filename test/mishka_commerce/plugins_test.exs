# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginsTest do
  # Not async: it puts plugins on an event every test sees, and a store's switch is a setting, which a
  # process of the node reads back.
  use MishkaCommerce.DataCase, async: false

  alias MishkaCmsCoreWeb.Live.Admin.PageParts
  alias MishkaCommerce.{Events, Plugins, Test}
  alias MishkaCommerce.Test.Hooks
  alias MishkaCommerce.Test.Kinds.Rate

  setup do
    %{store: Test.store()}
  end

  test "a kind lists the plugins that run, in their order, and one by its key", %{
    store: %{site: site}
  } do
    assert Plugins.all(Rate, site.id) == []

    Test.plug_in(Hooks.FlatRate)
    Test.plug_in(Hooks.FreeRate)

    assert Plugins.all(Rate, site.id) == [Hooks.FreeRate, Hooks.FlatRate]
    assert Plugins.fetch(Rate, "test.flat", site.id) == {:ok, Hooks.FlatRate}
    assert Plugins.fetch(Rate, "test.gone", site.id) == :error
    assert [%Rate{label: "Free delivery"}, %Rate{key: "test.flat"}] = Plugins.infos(Rate, site.id)
  end

  test "reading a kind asks no plugin and makes no query", %{store: %{site: site}} do
    Test.plug_in(Hooks.FlatRate)
    assert {[_flat], 0} = Test.queries(fn -> Plugins.all(Rate, site.id) end)
  end

  test "a store's switch hides a plugin from that store alone, and tells its pages", %{
    store: store
  } do
    Test.plug_in(Hooks.FlatRate)
    Test.listen(store, "plugins")
    Test.switch!(store, "test.flat", false)

    assert Plugins.all(Rate, store.site.id) == []
    assert Plugins.installed(Rate) == [Hooks.FlatRate]
    assert Plugins.all(Rate, Test.store().site.id) == [Hooks.FlatRate]
    assert_receive {:commerce, "plugins", :switched, %{id: "test.flat"}}
  end

  test "only who may extend the store turns a switch", %{store: %{site: site} = store} do
    refused = Test.actor(store, ["admin:dashboard:commerce:settings"])
    allowed = Test.actor(store, ["admin:dashboard:commerce:extend"])

    assert {:error, _forbidden} = Plugins.switch(refused, "test.flat", false, site.id)
    assert Plugins.on?("test.flat", site.id)
    assert {:ok, false} = Plugins.switch(allowed, "test.flat", false, site.id)
    refute Plugins.on?("test.flat", site.id)
  end

  describe "a slot" do
    setup %{store: %{site: site}} do
      Test.plug_in(Hooks.SideCard)
      Test.plug_in(Hooks.QuietCard)
      %{context: %{site_id: site.id, actor: %{site_id: nil, permissions: [%{name: "*"}]}}}
    end

    defp cards(context, page \\ "commerce.order", kind \\ :panel),
      do: page |> PageParts.all(kind, context) |> Enum.map(& &1.key)

    test "is drawn at its place and at no other", %{context: context} do
      assert [%{key: "test.side_card", area: "side", label: "Side card"}] =
               PageParts.all("commerce.order", :panel, context)

      assert cards(context, "commerce.order", :header_action) == []
      assert cards(context, "commerce.product") == []
    end

    test "follows the store's switch, its own word and the reader's permissions", %{
      store: store,
      context: context
    } do
      assert cards(Map.put(context, :hide, true)) == []
      assert cards(%{context | actor: %{site_id: nil, permissions: []}}) == []

      Test.switch!(store, "test.quiet_card", true)
      assert cards(context) == ["test.quiet_card", "test.side_card"]

      Test.switch!(store, "test.side_card", false)
      assert cards(context) == ["test.quiet_card"]
    end
  end

  test "a contract refuses a name that is not its sort of event" do
    code = fn kind, on ->
      """
      defmodule MishkaCommerce.Test.Hooks.Wrong#{System.unique_integer([:positive])} do
        use #{inspect(kind)}, #{on}, key: "test.wrong", label: "Wrong", summary: "Wrong."
        def ask(payload, _site_id), do: {:ok, payload}
        def heard(_payload, _site_id), do: :ok
      end
      """
    end

    for {kind, on} <- [
          {MishkaCommerce.Plugin.Question, "on: #{inspect(Events.order_paid())}"},
          {MishkaCommerce.Plugin.Notice, "on: #{inspect(Events.order_before_place())}"},
          {MishkaCommerce.Slot, "place: #{inspect(Events.order_paid())}"}
        ] do
      assert_raise CompileError, ~r/is not a/, fn -> Code.compile_string(code.(kind, on)) end
    end
  end
end
