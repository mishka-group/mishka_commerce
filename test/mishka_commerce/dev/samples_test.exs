# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Dev.SamplesTest do
  # Not async: a site's languages are a setting, which a process of the node reads back, and the build
  # says what it is in the application's environment.
  use MishkaCommerce.DataCase, async: false

  import MishkaCommerce.Test.Pay, only: [by_hand?: 0]

  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.Dev.{Samples, SampleTax}
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Hooks.Seed
  alias MishkaCommerce.Pay.{Payment, Setup, Tax, TaxRequest}
  alias MishkaCommerce.Plugins
  alias MishkaCommerce.Test
  alias MishkaPay.Test, as: PayTest

  setup do
    settings = SettingsState.snapshot()
    on_exit(fn -> SettingsState.restore(settings) end)
  end

  defp sites do
    for name <- ["localhost", "site-a", "site-b"], into: %{} do
      %{site: site} = Test.store(name: name, host: "#{name}.localhost")
      {name, site.id}
    end
  end

  defp seed(site_id, attrs \\ %{}) do
    payload =
      Map.merge(
        %{
          key: "mishka_commerce",
          part: "samples",
          site_id: site_id,
          size: :normal,
          progress: fn _line -> :ok end,
          reports: []
        },
        attrs
      )

    {:reply, %{reports: [report]}} = Seed.call(payload)
    report
  end

  defp profile(site_id), do: MishkaCommerce.store_profile!(tenant: site_id, authorize?: false)

  defp people(site_id),
    do: Ash.read!(User, action: :read, tenant: site_id, authorize?: false, page: false)

  test "each development site becomes its store of the design" do
    sites = sites()
    for {_name, id} <- sites, do: seed(id)

    assert [
             {"USD", "KC", :imperial, ["en", "es"]},
             {"JPY", "MD", :metric, ["ja", "en"]},
             {"AED", "DB", :metric, ["ar", "en"]}
           ] =
             for(
               name <- ["localhost", "site-a", "site-b"],
               id = sites[name],
               %{state: :open} = store = profile(id),
               do: {store.currency, store.order_prefix, store.weight_unit, Languages.site(id)}
             )
  end

  test "its people hold what their role holds, and its moments count back from one now" do
    %{"localhost" => id} = sites()
    {:ok, sample} = Samples.open(id)

    assert %{name: "Nora Whitfield", site_id: ^id} = sample.actor
    assert Ash.can?({profile(id), :update}, sample.actor, tenant: id)

    packer = Enum.find(people(id), &(to_string(&1.email) == "packer@localhost.test"))
    refute Ash.can?({profile(id), :update}, packer, tenant: id)

    assert DateTime.diff(sample.now, Samples.ago(sample, 2, :day)) == 2 * 86_400
  end

  test "a second run makes nothing twice, and leaves what an admin changed" do
    %{"site-b" => id} = sites()
    seed(id)
    details = %{legal_name: "Renamed LLC", address: "Elsewhere"}
    MishkaCommerce.update_store_profile!(profile(id), details, authorize?: false)
    store = profile(id)
    {:ok, _kept} = MishkaCmsCore.Settings.put("site.languages", ["en"], site_id: id)
    people = people(id)

    again = seed(id)
    assert for({_area, %{made: made}} <- again, made > 0, do: made) == []
    assert profile(id) == store
    assert Languages.site(id) == ["en"]
    assert Enum.sort(Enum.map(people(id), & &1.id)) == Enum.sort(Enum.map(people, & &1.id))
  end

  test "each store has fields with values, and rules that ran on none of its orders" do
    for {_name, id} <- sites() do
      seed(id)
      scope = [tenant: id, authorize?: false]
      assert [_field, _another | _more] = MishkaCommerce.list_fields!(scope)
      assert [_type] = MishkaCommerce.list_record_types!(scope)
      assert [_rule, _other | _more] = MishkaCommerce.list_rules!(scope)
      assert MishkaCommerce.rule_runs!(scope) == []

      filled =
        scope |> MishkaCommerce.list_products!() |> Enum.count(&(&1.custom != %{}))

      assert filled > 0
    end
  end

  test "each store is paid as its design says, with no key that could be one" do
    sites = sites()

    paid =
      for name <- ["localhost", "site-a", "site-b"], id = sites[name] do
        seed(id)
        scope = [tenant: id, authorize?: false]
        connections = MishkaCommerce.pay_connections!(scope)
        assert Enum.all?(connections, &(&1.provider == "offline" or &1.mode == :test))
        payments = Ash.read!(Payment, scope)
        assert Enum.all?(payments, &(&1.currency == profile(id).currency))

        providers = connections |> Enum.map(& &1.provider) |> Enum.sort()
        countries = :test |> MishkaCommerce.tax_places!(scope) |> Enum.map(& &1.country)
        {providers, payments != [], countries}
      end

    by_hand = if by_hand?(), do: ["offline"], else: []

    assert paid == [
             {by_hand ++ ["stripe"], true, []},
             {["stripe"], true, ["JP"]},
             {by_hand ++ ["paypal", "stripe"], true, ["AE"]}
           ]
  end

  test "a sample store calls nobody, whatever is asked of it" do
    here = self()

    PayTest.stub_http(fn conn ->
      send(here, {:called, conn.host, conn.request_path})
      conn |> Plug.Conn.put_status(401) |> Req.Test.json(%{"error" => %{"message" => "no"}})
    end)

    %{"localhost" => id} = sites()
    seed(id)
    scope = [tenant: id, authorize?: false]
    line = %{reference: "one", amount: Money.new(:USD, 20), quantity: 1, tax_code: nil}

    assert {:error, sentence} =
             Tax.calculate(id, %{
               cart_id: Ash.UUID.generate(),
               currency: "USD",
               no_tax: false,
               address: %{country: "US", postal_code: "97214"},
               delivery: Money.new(:USD, 0),
               lines: [line]
             })

    connection = MishkaCommerce.pay_connection!("stripe", scope)
    assert Enum.any?(Setup.check(id, connection, "https://localhost/hook"), &(not &1.ok?))
    refute_received {:called, _host, _path}

    assert sentence =~ "keys" and sentence =~ "Payments"
    assert [missing] = Setup.missing(connection)
    assert missing =~ "No keys"
  end

  test "the sample tax is on for the kiln alone, taxes an order there, and no build but a developer's has it" do
    %{"localhost" => kiln, "site-a" => matcha} = sites()
    seed(kiln)
    seed(matcha)
    assert Plugins.on?(SampleTax, kiln)
    refute Plugins.on?(SampleTax, matcha)
    refute Plugins.on?(SampleTax, Test.store().site.id)

    owner = Test.actor(%{site: %{id: kiln}}, :owner)
    assert {:ok, false} = Plugins.switch(owner, SampleTax.__contract_values__().key, false, kiln)
    seed(kiln)
    refute Plugins.on?(SampleTax, kiln)

    assert SampleTax.modules() == []
    refute SampleTax in MishkaCommerce.Application.plugins()
    assert {:off, sentence} = SampleTax.state(kiln)
    assert sentence =~ "developer"
    dev? = Application.get_env(:mishka_cms_core, :env_dev?)
    on_exit(fn -> Application.put_env(:mishka_cms_core, :env_dev?, dev?) end)
    Application.put_env(:mishka_cms_core, :env_dev?, true)
    assert SampleTax.modules() == [SampleTax]
    assert SampleTax.state(kiln) == :on

    {:ok, request} =
      TaxRequest.builder(%{
        site_id: kiln,
        currency: "USD",
        in_prices: false,
        address: %{country: "US"},
        lines: [%{reference: "one", amount: Money.new(:USD, "50.00"), quantity: 1}]
      })

    assert {:ok, %{tax: tax}} = SampleTax.calculate(request)
    assert Money.equal?(tax, Money.new(:USD, "5.00"))
  end

  test "a store seeded with the text that is no key loses it at the next run" do
    %{"localhost" => id} = sites()
    seed(id)
    scope = [tenant: id, authorize?: false]
    connection = MishkaCommerce.pay_connection!("stripe", scope)
    at = Secret.place(connection, :test_keys, "secret_key")
    keys = %{"secret_key" => Secret.seal("a-sample-and-no-key", at)}
    Ash.Seed.update!(connection, %{test_keys: keys}, tenant: id)
    seed(id)
    assert MishkaCommerce.pay_connection!("stripe", scope).test_keys == %{}
  end

  test "a site of no sample store, a site that is no store and a stress run are left alone" do
    %{site: other} = Test.store()
    assert seed(other.id) == %{skipped: :no_sample_store}
    assert seed(other.id, %{size: :stress}) == %{skipped: :no_sample_store}
    assert people(other.id) == []

    empty = create_site!(name: "site-a", host: "site-a.localhost")
    assert seed(empty.id) == %{error: :not_a_store}
  end

  test "a production build refuses them and writes nothing" do
    %{"localhost" => id} = sites()
    before = profile(id)
    Application.put_env(:mishka_cms_core, :env_test?, false)
    on_exit(fn -> Application.put_env(:mishka_cms_core, :env_test?, true) end)

    assert seed(id) == %{error: :dev_in_production}
    assert profile(id) == before
    assert people(id) == []
  end

  describe "fill/5" do
    test "makes the missing rows alone, and says what it did" do
      %{"localhost" => id} = sites()
      test = self()
      {:ok, sample} = Samples.open(id, &send(test, {:line, &1}))
      make = fn row -> send(test, {:make, row["email"]}) end
      taken = hd(Samples.rows(sample, "customers"))["email"]
      create_user_with_permissions!([], site_id: id, email: taken)

      assert %{made: made, kept: 1} =
               Samples.fill(sample, "customers", User, {"email", :email}, make)

      assert made == length(Samples.rows(sample, "customers")) - 1
      refute_received {:make, ^taken}
      assert_received {:line, line}
      assert line =~ "customers, #{made} made, 1 kept"
    end
  end
end
