# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginRunNodeTest do
  # Not async: it puts plugins, and events that cannot run, before every store of the node.
  use MishkaCommerce.DataCase, async: false

  import ExUnit.CaptureLog

  alias MishkaCmsCore.Test.EventCannotRun
  alias MishkaCommerce.{Events, PluginRun, Plugins, Test}
  alias MishkaCommerce.Test.Hooks

  @question Events.cart_before_add()
  @email "buyer.of.a.cup@example.com"
  @notice Events.order_paid()
  @refused [:mishka_cms, :commerce_plugin, :refused]
  @told [:mishka_cms, :commerce_plugin, :told]

  setup do
    %{site: site} = Test.store()
    Test.watch_telemetry([@refused, @told], site.id)
    %{site_id: site.id}
  end

  defp ask(payload, site_id, opts \\ []), do: PluginRun.ask(@question, payload, site_id, opts)

  test "a store that never touched a switch has what the plugin says", %{site_id: site_id} do
    Test.plug_in(Hooks.SideCard)
    Test.plug_in(Hooks.QuietCard)
    assert Plugins.on?(Hooks.SideCard, site_id)
    refute Plugins.on?(Hooks.QuietCard, site_id)
  end

  test "a plugin put in for every store is off again for the tests that follow", %{
    site_id: site_id
  } do
    on_exit(fn -> refute Plugins.on?(Hooks.SideCard, site_id) end)
    Test.plug_in(Hooks.SideCard)
    assert Plugins.on?(Hooks.SideCard, site_id)
  end

  test "a question is refused when the plugin takes too long", %{site_id: site_id} do
    Test.plug_in(Hooks.Asked)

    assert {:refuse, sentence} = ask(%{do: :hang}, site_id, limit: 50)
    assert unmarked(sentence) =~ "The asked plugin did not answer in time"
    assert_receive {:telemetry, @refused, _, %{reason: :timeout}}
    assert Task.Supervisor.children(PluginRun.supervisor()) == []
  end

  test "a question is refused when a started plugin could not be loaded", %{site_id: site_id} do
    EventCannotRun.stub!([@question])

    capture_log(fn ->
      assert {:refuse, sentence} = ask(%{}, site_id)
      assert sentence =~ "could not be started"
    end)

    assert_receive {:telemetry, @refused, _, %{reason: :cannot_run}}
  end

  test "a question is refused by a plugin that stops the others and does not say it refuses", %{
    site_id: site_id
  } do
    Test.plug_in(Hooks.Plain)
    Test.plug_in(Hooks.AskedNext)

    capture_log(fn -> assert {:refuse, _ours} = ask(%{plain: :halt}, site_id) end)
    assert_receive {:telemetry, @refused, _, %{plugin: nil, reason: :wrong_reply}}
  end

  test "a question is refused by another package's plain hook, which has no switch", %{
    site_id: site_id
  } do
    Test.plug_in(Hooks.Plain)
    assert {:refuse, "Refused plainly."} = ask(%{plain: :refuse}, site_id)
    assert {:ok, _payload} = ask(%{}, site_id)

    log =
      capture_log(fn ->
        assert {:refuse, sentence} = ask(%{plain: :raise, email: @email}, site_id)
        assert unmarked(sentence) =~ "A plugin of this store stopped with an error"
      end)

    assert log =~ "Hooks.Plain on #{@question} failed"
    refute log =~ @email
  end

  test "a notice never fails its caller when a plugin could not be loaded", %{site_id: site_id} do
    EventCannotRun.stub!([@notice])

    capture_log(fn ->
      assert :ok = PluginRun.tell(@notice, %{}, site_id)
      assert_receive {:telemetry, @told, _, %{outcome: :cannot_run}}
    end)
  end

  defp unmarked(sentence), do: MishkaCmsCore.Test.Text.unmarked(sentence)
end
