# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.PluginRunTest do
  use MishkaCommerce.DataCase, async: true

  import ExUnit.CaptureLog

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
      store: store,
      site_id: site_id
    } do
      Test.plug_in(store, Hooks.AskedNext)
      Test.plug_in(store, Hooks.Asked)

      assert {:ok, %{unit_price: price, site_id: ^site_id}} =
               ask(%{unit_price: Money.new(:USD, 10), do: :discount}, site_id)

      assert Money.equal?(price, Money.new(:USD, 18))

      assert_receive {:telemetry, [_, _, :run, :stop], %{duration: _},
                      %{plugin: "test.asked", outcome: :ok, failure: nil}}
    end

    test "takes only what it says may change, whatever else a plugin does to the payload", %{
      store: store,
      site_id: site_id
    } do
      Test.plug_in(store, Hooks.Asked)
      given = %{unit_price: Money.new(:USD, 10), cart: %{id: "c1"}, quantity: 2}
      kept = Map.put(given, :site_id, site_id)

      for how <- [:rewrite, :drop] do
        asked = Map.put(given, :do, how)
        assert {:ok, answered} = ask(asked, site_id)
        assert Map.delete(answered, :do) == kept
      end
    end

    test "is refused with the plugin's own sentence, and no later plugin can undo it", %{
      store: store,
      site_id: site_id
    } do
      Test.plug_in(store, Hooks.Asked)
      Test.plug_in(store, Hooks.AskedNext)

      assert {:refuse, "We do not sell this today."} = ask(%{do: :refuse}, site_id)

      assert_receive {:telemetry, @refused, _,
                      %{plugin: "test.asked", reason: :refused, event: @question}}

      refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
    end

    test "is refused by a refusal left in the payload, under a text key too", %{
      store: store,
      site_id: site_id
    } do
      Test.plug_in(store, Hooks.Asked)
      Test.plug_in(store, Hooks.AskedNext)

      for key <- [:refuse, "refuse"] do
        assert {:refuse, "No."} = ask(%{do: {:put, key, "No."}}, site_id)
        refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
      end
    end

    test "is refused, and says it was wrong, by a refusal with no sentence", %{
      store: store,
      site_id: site_id
    } do
      Test.plug_in(store, Hooks.Asked)
      Test.plug_in(store, Hooks.AskedNext)

      for why <- [nil, false, "", "  ", :no, 42, <<255>>, %{text: "No."}],
          how <- [{:answer, {:refuse, why}}, {:put, :refuse, why}, {:put, "refuse", why}] do
        {answer, _log} = with_log(fn -> ask(%{do: how}, site_id) end)

        assert {:refuse, sentence} = answer
        assert unmarked(sentence) =~ "The asked plugin stopped this and did not say why"
        assert_receive {:telemetry, @refused, _, %{plugin: "test.asked", reason: :wrong_reply}}
        refute_received {:telemetry, _, _, %{plugin: "test.asked_next"}}
      end
    end

    test "is refused by an answer that is not one", %{store: store, site_id: site_id} do
      Test.plug_in(store, Hooks.Asked)

      for wrong <- [:yes, nil, :ok, {:ok, nil}, {:ok, []}, {:ok, URI.parse("/")}, {:error, "No."}] do
        {answer, _log} = with_log(fn -> ask(%{do: {:answer, wrong}}, site_id) end)
        assert {:refuse, _ours} = answer
        assert_receive {:telemetry, @refused, _, %{plugin: "test.asked", reason: :wrong_reply}}
      end
    end

    for {how, reason} <- [raise: :raised, throw: :raised, exit: :exited, die: :exited] do
      test "is refused when the plugin does #{how}", %{store: store, site_id: site_id} do
        Test.plug_in(store, Hooks.Asked)

        capture_log(fn ->
          assert {:refuse, sentence} = ask(%{do: unquote(how)}, site_id)
          assert unmarked(sentence) =~ "The asked plugin stopped with an error"
        end)

        assert_receive {:telemetry, @refused, _, %{plugin: "test.asked", reason: unquote(reason)}}
      end
    end

    test "is answered in the language of who asks", %{store: store, site_id: site_id} do
      Test.plug_in(store, Hooks.Asked)
      Gettext.put_locale(MishkaCmsCore.Gettext, "ar")
      assert {:refuse, "ar"} = ask(%{do: :speak}, site_id)
    end

    test "is not put to a plugin the store switched off", %{store: store, site_id: site_id} do
      Test.plug_in(store, Hooks.Asked)
      Test.switch!(store, "test.asked", false)

      assert {:ok, _payload} = ask(%{do: :refuse}, site_id)

      other = Test.store()
      Test.plug_in(other, Hooks.Asked)
      assert {:refuse, _sentence} = ask(%{do: :refuse}, other.site.id)
    end

    test "is put to every plugin that was on as it was asked, one switched off meanwhile too", %{
      store: store,
      site_id: site_id
    } do
      Test.plug_in(store, Hooks.Asked)
      Test.plug_in(store, Hooks.AskedNext)
      off = fn -> Test.switch!(store, "test.asked_next", false) end
      asked = %{unit_price: Money.new(:USD, 10), do: {:meet, self()}}

      asking = Task.async(fn -> ask(asked, site_id) end)
      assert_receive {:met, plugin}
      off.()
      send(plugin, :go_on)

      assert {:ok, %{unit_price: price}} = Task.await(asking)
      assert Money.equal?(price, Money.new(:USD, 20))
      assert {:ok, %{unit_price: price}} = ask(%{asked | do: nil}, site_id)
      assert Money.equal?(price, Money.new(:USD, 10))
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
    test "reaches its plugins, with the store", %{store: store, site_id: site_id} do
      Test.plug_in(store, Hooks.Heard)
      assert :ok = PluginRun.tell(@notice, %{order: 7, test: self()}, site_id)
      assert_receive {:heard, 7, ^site_id}
      assert_receive {:telemetry, @told, _, %{event: @notice, outcome: :ok}}
    end

    for how <- [:raise, :exit] do
      test "never fails its caller, and reaches the next plugin, when one does #{how}", %{
        store: store,
        site_id: site_id
      } do
        Test.plug_in(store, Hooks.HeardBadly)
        Test.plug_in(store, Hooks.Heard)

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

    for {how, outcome} <- [hang: :timeout, die: :exited] do
      test "reaches the next plugin when one does #{how}, and the health of the one says so", %{
        store: store,
        site_id: site_id
      } do
        Test.plug_in(store, Hooks.HeardBadly)
        Test.plug_in(store, Hooks.Heard)

        log =
          capture_log(fn ->
            payload = %{order: 7, test: self(), fail: unquote(how)}
            assert :ok = PluginRun.tell(@notice, payload, site_id, limit: 50)
            assert_receive {:heard, 7, ^site_id}
            assert_receive {:telemetry, @told, _, %{outcome: :ok}}
          end)

        assert log =~ "test.heard_badly on commerce:order:paid"

        assert_receive {:telemetry, @run_stop, _,
                        %{plugin: "test.heard_badly", outcome: unquote(outcome), failure: "" <> _}}
      end
    end

    test "is not heard by a plugin the store switched off", %{store: store, site_id: site_id} do
      Test.plug_in(store, Hooks.Heard)
      Test.switch!(store, "test.heard", false)
      PluginRun.tell(@notice, %{test: self()}, site_id)

      assert_receive {:telemetry, @told, _, _}
      refute_received {:heard, _, _}
    end
  end

  describe "nothing of a buyer is written down" do
    # Each way the test's plugin fails, with the buyer's email in the payload and in the failure.
    for how <- [:raise, :throw, :exit, :die, :no_clause, :key_error, :wrong, :hang] do
      test "when a question's plugin does #{how}", %{store: store, site_id: site_id} do
        Test.plug_in(store, Hooks.Asked)
        payload = %{do: unquote(how), email: @email, customer: %{email: @email}}

        log = capture_log(fn -> assert {:refuse, _} = ask(payload, site_id, limit: 200) end)

        refute log =~ @email
        refute_told(@email)
      end
    end

    for how <- [:raise, :exit] do
      test "when a notice's plugin, or a plain hook, does #{how}", %{
        store: store,
        site_id: site_id
      } do
        Test.plug_in(store, Hooks.HeardBadly)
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
