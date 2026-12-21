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

  @question Events.cart_before_add()
  @email "buyer.of.a.cup@example.com"
  @notice Events.order_paid()
  @refused [:mishka_cms, :commerce_plugin, :refused]
  @run_stop [:mishka_cms, :commerce_plugin, :run, :stop]
  @told [:mishka_cms, :commerce_plugin, :told]

  setup do
    %{site: site} = store = Test.store()
    Test.watch_telemetry([@refused, @run_stop, @told], site.id)
    %{store: store, site_id: site.id}
  end

  defp ask(payload, site_id, opts \\ []), do: PluginRun.ask(@question, payload, site_id, opts)

  describe "a question" do
    test "nobody answers goes on, and costs no query", %{site_id: site_id} do
      assert {{:ok, %{order: 1, site_id: ^site_id}}, 0} =
               Test.queries(fn -> ask(%{order: 1}, site_id) end)
    end

    test "goes through its plugins in their order, each given what the last changed", %{
      site_id: site_id
    } do
      Test.plug_in(Hooks.AskedNext)
      Test.plug_in(Hooks.Asked)

      assert {:ok, %{unit_price_minor: 1_800, site_id: ^site_id}} =
               ask(%{unit_price_minor: 1_000, do: :discount}, site_id)

      assert_receive {:telemetry, [_, _, :run, :stop], %{duration: _},
                      %{plugin: "test.asked", outcome: :ok, failure: nil}}
    end

    test "takes only what it says may change, whatever else a plugin does to the payload", %{
      site_id: site_id
    } do
      Test.plug_in(Hooks.Asked)
      given = %{unit_price_minor: 1_000, cart: %{id: "c1"}, quantity: 2}
      kept = Map.put(given, :site_id, site_id)

      for how <- [:rewrite, :drop] do
        asked = Map.put(given, :do, how)
        assert {:ok, answered} = ask(asked, site_id)
        assert Map.delete(answered, :do) == kept
      end
    end

    test "is refused with the plugin's own sentence, and no later plugin can undo it", %{
      site_id: site_id
    } do
      Test.plug_in(Hooks.Asked)
      Test.plug_in(Hooks.AskedNext)

      assert {:refuse, "We do not sell this today."} = ask(%{do: :refuse}, site_id)

      assert_receive {:telemetry, @refused, _,
                      %{plugin: "test.asked", reason: :refused, event: @question}}

      refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
    end

    test "is refused by a refusal left in the payload, under a text key too", %{site_id: site_id} do
      Test.plug_in(Hooks.Asked)
      Test.plug_in(Hooks.AskedNext)

      for key <- [:refuse, "refuse"] do
        assert {:refuse, "No."} = ask(%{do: {:put, key, "No."}}, site_id)
        refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
      end
    end

    test "is refused, and says it was wrong, by a refusal with no sentence", %{site_id: site_id} do
      Test.plug_in(Hooks.Asked)
      Test.plug_in(Hooks.AskedNext)

      for why <- [nil, false, "", "  ", :no, 42, <<255>>, %{text: "No."}],
          how <- [{:answer, {:refuse, why}}, {:put, :refuse, why}, {:put, "refuse", why}] do
        {answer, _log} = with_log(fn -> ask(%{do: how}, site_id) end)

        assert {:refuse, sentence} = answer
        assert unmarked(sentence) =~ "The asked plugin stopped this and did not say why"
        assert_receive {:telemetry, @refused, _, %{plugin: "test.asked", reason: :wrong_reply}}
        refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
      end
    end

    test "is refused by an answer that is not one", %{site_id: site_id} do
      Test.plug_in(Hooks.Asked)

      for wrong <- [:yes, nil, :ok, {:ok, nil}, {:ok, []}, {:ok, URI.parse("/")}, {:error, "No."}] do
        {answer, _log} = with_log(fn -> ask(%{do: {:answer, wrong}}, site_id) end)
        assert {:refuse, _ours} = answer
        assert_receive {:telemetry, @refused, _, %{plugin: "test.asked", reason: :wrong_reply}}
      end
    end

    test "is refused by a plugin that stops the others and does not say it refuses", %{
      site_id: site_id
    } do
      Test.plug_in(Hooks.Plain)
      Test.plug_in(Hooks.AskedNext)

      capture_log(fn -> assert {:refuse, _ours} = ask(%{plain: :halt}, site_id) end)
      assert_receive {:telemetry, @refused, _, %{plugin: nil, reason: :wrong_reply}}
    end

    for {how, reason} <- [raise: :raised, throw: :raised, exit: :exited, die: :exited] do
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

    test "is not put to a plugin the store switched off", %{store: store, site_id: site_id} do
      Test.plug_in(Hooks.Asked)
      Test.switch!(store, "test.asked", false)

      assert {:ok, _payload} = ask(%{do: :refuse}, site_id)
      assert {:refuse, _sentence} = ask(%{do: :refuse}, Test.store().site.id)
    end

    test "is put to every plugin that was on as it was asked, one switched off meanwhile too", %{
      store: store,
      site_id: site_id
    } do
      Test.plug_in(Hooks.Asked)
      Test.plug_in(Hooks.AskedNext)
      off = fn -> Test.switch!(store, "test.asked_next", false) end
      asked = %{unit_price_minor: 1_000, do: {:meet, self()}}

      asking = Task.async(fn -> ask(asked, site_id) end)
      assert_receive {:met, plugin}
      off.()
      send(plugin, :go_on)

      assert {:ok, %{unit_price_minor: 2_000}} = Task.await(asking)
      assert {:ok, %{unit_price_minor: 1_000}} = ask(%{asked | do: nil}, site_id)
    end

    test "must be one of ours", %{site_id: site_id} do
      for {event, payload, site_id} <- [
            {@notice, %{}, site_id},
            {"commerce:order:before_plcae", %{}, site_id},
            {@question, %{refuse: @email}, site_id},
            {@question, URI.parse(@email), site_id},
            {@question, %{email: @email}, nil}
          ] do
        error = assert_raise ArgumentError, fn -> PluginRun.ask(event, payload, site_id) end
        refute error.message =~ @email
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

        assert log =~ "HeardBadly on commerce:order:paid failed"

        assert_receive {:telemetry, @run_stop, _,
                        %{plugin: "test.heard_badly", outcome: outcome, failure: failure}}

        assert {outcome, failure} in [
                 {:raised, "RuntimeError"},
                 {:exited, "exit with a tuple of 2 that starts with :noproc"}
               ]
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

  describe "nothing of a buyer is written down" do
    # Each way the test's plugin fails, with the buyer's email in the payload and in the failure.
    for how <- [:raise, :throw, :exit, :die, :no_clause, :key_error, :wrong, :hang] do
      test "when a question's plugin does #{how}", %{site_id: site_id} do
        Test.plug_in(Hooks.Asked)
        payload = %{do: unquote(how), email: @email, customer: %{email: @email}}

        log = capture_log(fn -> assert {:refuse, _} = ask(payload, site_id, limit: 200) end)

        refute log =~ @email
        refute_told(@email)
      end
    end

    for how <- [:raise, :exit] do
      test "when a notice's plugin, or a plain hook, does #{how}", %{site_id: site_id} do
        Test.plug_in(Hooks.HeardBadly)
        payload = %{fail: unquote(how), email: @email}

        log =
          capture_log(fn ->
            PluginRun.tell(@notice, payload, site_id)
            assert_receive {:telemetry, @told, _, _} = told
            send(self(), told)
          end)

        assert log =~ "HeardBadly"
        refute log =~ @email
        refute_told(@email)
      end
    end
  end

  defp refute_told(secret) do
    receive do
      {:telemetry, _event, _measurements, metadata} ->
        refute inspect(metadata, limit: :infinity, printable_limit: :infinity) =~ secret
        refute_told(secret)
    after
      0 -> :ok
    end
  end

  defp unmarked(sentence), do: MishkaCmsCore.Test.Text.unmarked(sentence)
end
