# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginRunTest do
  # Not async: it puts plugins on events every test sees, and a store's switch is a setting, which a
  # process of the node reads back.
  use MishkaCommerce.DataCase, async: false

  import ExUnit.CaptureLog

  alias MishkaCmsCore.Test.EventCannotRun
  alias MishkaCommerce.{Events, PluginRun, Test}
  alias MishkaCommerce.Test.Hooks

  @question Events.order_before_place()
  @notice Events.order_paid()
  @refused [:mishka_cms, :commerce_plugin, :refused]
  @run [:mishka_cms, :commerce_plugin, :run]
  @told [:mishka_cms, :commerce_plugin, :told]

  setup do
    %{site: site} = store = Test.store()
    Test.watch_telemetry([@refused, @run ++ [:stop], @run ++ [:exception], @told], site.id)
    %{store: store, site_id: site.id}
  end

  defp ask(payload, site_id, opts \\ []), do: PluginRun.ask(@question, payload, site_id, opts)

  describe "a question" do
    test "nobody answers goes on, and costs no query", %{site_id: site_id} do
      assert {{:ok, %{order: 1, site_id: ^site_id}}, 0} =
               Test.queries(fn -> ask(%{order: 1}, site_id) end)
    end

    test "goes through its plugins in their order, each given what the last answered", %{
      site_id: site_id
    } do
      Test.plug_in(Hooks.AskedNext)
      Test.plug_in(Hooks.Asked)

      assert {:ok, %{seen_by: ^site_id, next_saw: ^site_id}} = ask(%{}, site_id)

      assert_receive {:telemetry, [_, _, :run, :stop], %{duration: _},
                      %{plugin: "test.asked", outcome: :ok}}
    end

    test "is refused with the plugin's own sentence, and the next one is not asked", %{
      site_id: site_id
    } do
      Test.plug_in(Hooks.Asked)
      Test.plug_in(Hooks.AskedNext)

      assert {:refuse, "We do not sell this today."} = ask(%{do: :refuse}, site_id)

      assert_receive {:telemetry, @refused, _,
                      %{plugin: "test.asked", reason: :refused, event: @question}}

      refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
    end

    for {how, reason} <- [raise: :raised, exit: :exited, wrong: :raised, empty_refusal: :raised] do
      test "is refused when the plugin does #{how}", %{site_id: site_id} do
        Test.plug_in(Hooks.Asked)

        capture_log(fn ->
          assert {:refuse, sentence} = ask(%{do: unquote(how)}, site_id)
          assert unmarked(sentence) =~ "The asked plugin stopped with an error"
        end)

        assert_receive {:telemetry, @refused, _, %{plugin: "test.asked", reason: unquote(reason)}}
      end
    end

    test "is refused when the plugin takes too long", %{site_id: site_id} do
      Test.plug_in(Hooks.Asked)

      assert {:refuse, sentence} = ask(%{do: :hang}, site_id, limit: 50)
      assert unmarked(sentence) =~ "The asked plugin did not answer in time"
      assert_receive {:telemetry, @refused, _, %{reason: :timeout}}
      assert Task.Supervisor.children(PluginRun.supervisor()) == []
    end

    test "is refused when a started plugin could not be loaded", %{site_id: site_id} do
      EventCannotRun.stub!([@question])

      capture_log(fn ->
        assert {:refuse, sentence} = ask(%{}, site_id)
        assert sentence =~ "could not be started"
      end)

      assert_receive {:telemetry, @refused, _, %{reason: :cannot_run}}
    end

    test "is answered in the language of who asks", %{site_id: site_id} do
      Test.plug_in(Hooks.Asked)
      Gettext.put_locale(MishkaCmsCore.Gettext, "ar")
      assert {:refuse, "ar"} = ask(%{do: :speak}, site_id)
    end

    test "is refused by another package's plain hook, which has no switch", %{site_id: site_id} do
      Test.plug_in(Hooks.PlainRefusal)
      assert {:refuse, "Refused plainly."} = ask(%{do: :plain}, site_id)
      assert {:ok, _payload} = ask(%{}, site_id)
    end

    test "is not put to a plugin the store switched off", %{store: store, site_id: site_id} do
      Test.plug_in(Hooks.Asked)
      Test.switch!(store, "test.asked", false)

      assert {:ok, _payload} = ask(%{do: :refuse}, site_id)
      assert {:refuse, _sentence} = ask(%{do: :refuse}, Test.store().site.id)
    end

    test "must be one of ours", %{site_id: site_id} do
      assert_raise FunctionClauseError, fn -> PluginRun.ask(@notice, %{}, site_id) end

      assert_raise FunctionClauseError, fn ->
        PluginRun.ask("commerce:order:before_plcae", %{}, site_id)
      end
    end
  end

  describe "a notice" do
    test "reaches its plugins, with the store", %{site_id: site_id} do
      Test.plug_in(Hooks.Heard)
      assert :ok = PluginRun.tell(@notice, %{order: 7, test: self()}, site_id)
      assert_receive {:heard, 7, ^site_id}
      assert_receive {:telemetry, @told, _, %{event: @notice, outcome: :ok}}
    end

    for how <- [:raise, :exit] do
      test "never fails its caller, and reaches the next plugin, when one does #{how}", %{
        site_id: site_id
      } do
        Test.plug_in(Hooks.HeardBadly)
        Test.plug_in(Hooks.Heard)

        log =
          capture_log(fn ->
            payload = %{order: 7, test: self(), fail: unquote(how)}
            assert :ok = PluginRun.tell(@notice, payload, site_id)
            assert_receive {:heard, 7, ^site_id}
            assert_receive {:telemetry, @told, _, %{outcome: :ok}}
          end)

        assert log =~ "HeardBadly failed on commerce:order:paid"
        assert_receive {:telemetry, [_, _, :run, :exception], _, %{plugin: "test.heard_badly"}}
      end
    end

    test "never fails its caller when a plugin could not be loaded", %{site_id: site_id} do
      EventCannotRun.stub!([@notice])

      capture_log(fn ->
        assert :ok = PluginRun.tell(@notice, %{}, site_id)
        assert_receive {:telemetry, @told, _, %{outcome: :cannot_run}}
      end)
    end

    test "is not heard by a plugin the store switched off", %{store: store, site_id: site_id} do
      Test.plug_in(Hooks.Heard)
      Test.switch!(store, "test.heard", false)
      PluginRun.tell(@notice, %{test: self()}, site_id)

      assert_receive {:telemetry, @told, _, _}
      refute_received {:heard, _, _}
    end
  end

  defp unmarked(sentence), do: MishkaCmsCore.Test.Text.unmarked(sentence)
end
