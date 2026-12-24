# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.SecretsTest do
  @moduledoc """
  A secret somebody saved or just typed is in nothing the server sends back or writes down: not the page, not
  what the socket is sent later, not the log, not the crash report of the page.

  A person's own data is sensitive too, but its form has to show it to be corrected: `personal/1` names those fields,
  and any other sensitive field has to be a secret. The code of a pickup is among them: the buyer says it at the counter,
  it opens one parcel and nothing of the store, and who types it has to see it. No log or event holds it.
  """

  use MishkaCommerce.ConnCase, async: false

  import ExUnit.CaptureLog

  alias AshEvents.Events.ReplayChangeWrapper
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Resources.Changes.SealSecrets
  alias MishkaCommerce.Samples.{Connection, Order, Rule}
  alias MishkaCommerceWeb.FieldTypes.StructFields
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo

  @path "/admin/dashboard/commerce-pieces/forms"
  @kept "hush-kept"
  @typed "hush-typed"

  defp connection! do
    Connection
    |> Ash.Changeset.for_create(:create, %{
      name: "Bank",
      token: @kept,
      settings: %{
        "url" => "https://a.test",
        "api_key" => @kept,
        "signing_secret" => @kept,
        "days" => 3,
        "every" => "day"
      }
    })
    |> Ash.create!()
  end

  defp page(conn, query) do
    {:ok, view, html} = live(conn, @path <> "?" <> URI.encode_query(query))
    at_rest(view)
    {view, html}
  end

  defp again(%resource{id: id}), do: Ash.get!(resource, id)

  defp typed(settings, token, name \\ "Bank") do
    %{"form" => %{"name" => name, "token" => token, "settings" => settings}}
  end

  test "open, refused, saved and opened again: neither the kept secret nor the typed one comes back",
       %{conn: conn} do
    row = connection!()

    log =
      capture_log(fn ->
        {view, html} = page(conn, show: "connection", connection: row.id)
        refute html =~ "hush"
        assert render(view) =~ "Saved, not shown"

        secrets = %{"api_key" => @typed, "signing_secret" => @typed}
        settings = &%{"url" => &1, "days" => "5", "every" => "day", "password_fields" => secrets}
        form = &form(view, "#sample-connection-form", &1)

        for {act, params} <- [
              {:change, typed(settings.("nonsense"), @typed)},
              {:save, typed(settings.("nonsense"), @typed, "")},
              {:save, typed(settings.("https://b.test"), @typed)}
            ] do
          html =
            if act == :change,
              do: params |> form.() |> render_change(),
              else: params |> form.() |> render_submit()

          refute html =~ "hush"
          refute render(view) =~ "hush"
        end

        refute view.pid |> :sys.get_state() |> inspect(limit: :infinity) =~ "hush"
      end)

    refute log =~ "hush"

    saved = again(row)
    assert Secret.open(saved.token, Secret.place(saved, :token)) == {:ok, @typed}

    assert Secret.open(saved.settings["api_key"], Secret.place(saved, :settings, "api_key")) ==
             {:ok, @typed}

    refute inspect(saved, limit: :infinity) =~ "hush"
    refute saved.settings["api_key"] =~ "hush"
  end

  test "a box left empty keeps the secret, and removing one is said and done", %{conn: conn} do
    row = connection!()
    {view, _html} = page(conn, show: "connection", connection: row.id)

    settings = %{
      "url" => "https://a.test",
      "days" => "9",
      "every" => "day",
      "password_fields" => %{"api_key" => "", "signing_secret" => ""}
    }

    view |> form("#sample-connection-form", typed(settings, "")) |> render_submit()
    kept = again(row)

    assert %{"days" => 9} = kept.settings
    assert Secret.open(kept.token, Secret.place(kept, :token)) == {:ok, @kept}

    assert Secret.open(kept.settings["api_key"], Secret.place(kept, :settings, "api_key")) ==
             {:ok, @kept}

    assert Secret.open(
             kept.settings["signing_secret"],
             Secret.place(kept, :settings, "signing_secret")
           ) == {:ok, @kept}

    forgetting = Map.put(settings, "forget", ["signing_secret"])
    view |> form("#sample-connection-form", typed(forgetting, "")) |> render_submit()
    removed = again(row)

    refute is_map_key(removed.settings, "signing_secret")

    assert Secret.open(removed.settings["api_key"], Secret.place(removed, :settings, "api_key")) ==
             {:ok, @kept}

    forgotten = removed |> Ash.Changeset.for_update(:forget_token, %{}) |> Ash.update!()
    assert forgotten.token == nil
  end

  test "the box of a secret writes no value, whatever it is handed" do
    for draw <- [&UIAdapter.password_input/1, &UIAdapter.secret_input/1],
        kept <- [true, false, "hush-hush-1234", @kept] do
      html =
        rendered_to_string(
          draw.(%{__changed__: nil, id: "a", name: "a", value: @kept, saved: true, kept: kept})
        )

      refute html =~ "hush"
      refute html =~ "value="
    end
  end

  test "the wizard's review and a record to read say only that one is set", %{conn: conn} do
    rule =
      Rule
      |> Ash.Changeset.for_create(:create, %{
        look: "shop",
        settings: %{"url" => "https://a.test", "api_key" => @kept}
      })
      |> Ash.create!()

    order = Order |> Ash.Changeset.for_create(:create, %{token: @kept}) |> Ash.create!()

    for {show, id} <- [rule: rule.id, order: order.id] do
      {view, html} = page(conn, [{:show, show}, {show, id}])
      refute html <> render(view) =~ "hush"
      assert render(view) =~ "Set, not shown"
    end
  end

  test "every form of Commerce keeps its secrets this way, in one of its own templates" do
    for resource <- Ash.Domain.Info.resources(MishkaCommerce) ++ [Connection, Rule],
        MishkaGervaz.Resource in Spark.extensions(resource),
        [_ | _] = fields <- [FormInfo.fields(resource)] do
      {:ok, template} = FormInfo.mishka_gervaz_form_presentation_template(resource)
      assert inspect(template) =~ "MishkaCommerceWeb.FormTemplates.", inspect(resource)

      for %{name: name, type: type} <- fields,
          attribute = Ash.Resource.Info.attribute(resource, name),
          attribute.sensitive? or type == :password or type == StructFields,
          name not in personal(resource) do
        assert type in [:password, StructFields],
               "#{inspect(resource)}.#{name} is drawn as #{type}"

        assert attribute.sensitive?, "#{inspect(resource)}.#{name} is not sensitive"

        assert seals?(resource, name), "#{inspect(resource)}.#{name} is saved with no SealSecrets"
      end
    end
  end

  defp personal(MishkaCommerce.Buyers.Customer),
    do: [:name, :local_name, :email, :phone, :tax_number]

  defp personal(MishkaCommerce.Delivery.FetchForm), do: [:code]

  defp personal(MishkaCommerce.Buyers.Address),
    do: [:name, :line1, :line2, :city, :region, :postcode, :phone]

  defp personal(MishkaCommerce.Buyers.CustomerNote), do: [:text]
  defp personal(MishkaCommerce.Buyers.StoreCredit), do: [:reason]
  defp personal(MishkaCommerce.Buyers.TagForm), do: [:tag]
  defp personal(MishkaCommerce.Buyers.TaxForm), do: [:number, :tax_number]

  defp personal(MishkaCommerce.Orders.NewForm),
    do: [:email, :name, :line1, :line2, :postcode, :city, :region, :country, :phone]

  defp personal(MishkaCommerce.Orders.PlaceForm),
    do: [:email, :name, :line1, :line2, :postcode, :city, :region, :country, :phone]

  defp personal(MishkaCommerce.Extend.Webhook), do: [:secret_url]

  defp personal(_resource), do: []

  defp seals?(resource, name) do
    everywhere = Ash.Resource.Info.changes(resource)

    actions =
      resource |> Ash.Resource.Info.actions() |> Enum.filter(&(&1.type in [:create, :update]))

    for %{accept: accept} = action <- actions, name in accept do
      Enum.any?(everywhere ++ action.changes, fn
        %{change: {SealSecrets, opts}} ->
          opts[:attribute] == name

        %{change: {ReplayChangeWrapper, change: %{change: {SealSecrets, opts}}}} ->
          opts[:attribute] == name

        _another ->
          false
      end)
    end
    |> Enum.all?()
  end
end
