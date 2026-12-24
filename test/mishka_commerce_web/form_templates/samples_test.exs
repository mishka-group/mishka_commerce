# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.SamplesTest do
  @moduledoc "The form templates, field types and form window, on the sample page (`MishkaCommerce.Samples`)."

  use MishkaCommerce.ConnCase, async: false

  alias MishkaCommerce.Samples

  @path "/admin/dashboard/commerce-pieces/forms"

  defp page(conn, query) do
    {:ok, view, _html} = live(conn, @path <> "?" <> URI.encode_query(query))
    at_rest(view)
    view
  end

  defp sample!(resource, attrs),
    do: resource |> Ash.Changeset.for_create(:create, attrs) |> Ash.create!()

  defp again(%resource{id: id}), do: Ash.get!(resource, id)

  describe "Split" do
    test "the preview follows what is typed, and stands outside the form", %{conn: conn} do
      view = page(conn, show: "rate")
      view |> form("#sample-rate-form") |> render_change(%{"form" => %{"name" => "Express"}})

      assert view |> element("[data-role=sample-preview]") |> render() =~ "Express"
      refute has_element?(view, "#sample-rate-form [data-role=sample-preview]")
    end

    test "money is typed as people write it, and a refused amount stays as typed", %{conn: conn} do
      view = page(conn, show: "rate")
      typed = &%{"form" => %{"name" => "Express", "price" => &1}}

      refused = view |> form("#sample-rate-form") |> render_submit(typed.("12.345"))
      assert refused =~ "decimals"
      assert has_element?(view, "[data-role=commerce-money-input] input[value='12.345']")

      view |> form("#sample-rate-form") |> render_submit(typed.("1,000.01"))
      assert render(view) =~ "At most"

      view |> form("#sample-rate-form") |> render_submit(typed.("$12.50"))
      assert render(view) =~ ~s(price: Money.new(:USD, &quot;12.50&quot;)
    end

    test "a picked country stays picked while another is searched", %{conn: conn} do
      view = page(conn, show: "rate")
      form = &form(view, "#sample-rate-form", &1)

      form.(%{"form" => %{"countries" => ["", "FR"]}}) |> render_change()
      form.(%{"form" => %{"countries_search" => "turkiye"}}) |> render_change()

      assert has_element?(view, "input[type=checkbox][value=TR]")
      refute has_element?(view, "input[type=checkbox][value=FR]")
      assert has_element?(view, "input[type=hidden][name='form[countries][]'][value=FR]")

      form.(%{"form" => %{"name" => "EU", "price" => "1", "countries" => ["", "FR", "TR"]}})
      |> render_submit()

      assert render(view) =~ ~s(countries: [&quot;FR&quot;, &quot;TR&quot;])
    end

    test "nothing found is said", %{conn: conn} do
      view = page(conn, show: "rate")
      change = %{"form" => %{"countries_search" => "zzz"}}

      assert view |> form("#sample-rate-form", change) |> render_change() =~
               "No country is called"
    end
  end

  describe "Cards" do
    test "each card saves its own fields by itself", %{conn: conn} do
      policy = sample!(Samples.Policy, %{limit: 14})
      view = page(conn, show: "policy", policy: policy.id)

      view
      |> form("#sample-policy-returns-form")
      |> render_submit(%{"form" => %{"limit" => "30"}})

      assert %{limit: 30, guests: false} = again(policy)

      view
      |> form("#sample-policy-checkout-form")
      |> render_submit(%{"form" => %{"guests" => "true"}})

      assert %{limit: 30, guests: true} = again(policy)
    end

    test "a switch that saves at once sends its form as it is pressed", %{conn: conn} do
      view = page(conn, show: "policy")
      pressed = view |> element("#sample-policy-checkout-form input[role=switch]") |> render()

      assert pressed =~ "submit"
      assert pressed =~ "phx-change"
    end
  end

  describe "Read" do
    test "a record reads as labels and words, with nothing to type and no secret", %{conn: conn} do
      order =
        sample!(Samples.Order, %{
          number: "1024",
          paid: true,
          state: "sent",
          total: Money.new(:USD, "1234.50"),
          token: "hush-hush",
          placed_on: ~D[2026-12-02]
        })

      view = page(conn, show: "order", order: order.id)
      html = view |> element("#sample-order-form-wrapper") |> render()

      for said <- ["1024", "On its way", "$1,234.50", "Set, not shown", "Not set", "2026"],
          do: assert(html =~ said)

      refute html =~ "hush-hush"
      refute html =~ "<input"
      refute html =~ "<form"
    end
  end

  describe "a wizard" do
    test "goes through its steps, reviews them and saves", %{conn: conn} do
      view = page(conn, show: "rule")
      next = &(view |> form("#sample-rule-form", &1) |> render_submit())

      next.(%{"form" => %{"look" => "shop"}})
      add = "[data-role=commerce-rule-rows] [data-role=commerce-add-row]"
      view |> element(add) |> render_click()

      settings = %{
        "url" => "https://a.test",
        "password_fields" => %{"api_key" => "k-1"},
        "days" => "5"
      }

      condition = fn value ->
        %{
          "form" => %{
            "conditions" => %{
              "0" => %{"field" => "total", "op" => "at_least", "value" => value}
            },
            "settings" => settings
          }
        }
      end

      refused = next.(condition.("lots"))
      assert refused =~ "Type an amount in digits"
      assert has_element?(view, "[data-role=commerce-rule-rows] input[value=lots]")

      next.(condition.("50"))
      review = view |> element("[data-role=commerce-review]") |> render()

      for said <- ["Shop", "is at least", "$50.00", "Address: https://a.test", "Set, not shown"],
          do: assert(review =~ said)

      refute review =~ "k-1"

      next.(%{"form" => %{"settings" => settings}})
      assert render(view) =~ "%MishkaCommerce.Samples.Rule{"
    end

    test "a row can be taken off, and a kept key is never sent back", %{conn: conn} do
      rule =
        sample!(Samples.Rule, %{
          look: "shop",
          conditions: [%{"field" => "tag", "op" => "is", "value" => "blue"}],
          settings: %{"url" => "https://a.test", "api_key" => "hush-hush"}
        })

      view = page(conn, show: "rule", rule: rule.id)
      refute render(view) =~ "hush-hush"
      assert render(view) =~ "Saved, not shown"

      view |> element("[data-role=commerce-remove-row]") |> render_click()
      refute has_element?(view, "[data-role=commerce-rule-rows] [data-row]")
    end
  end

  describe "the form window" do
    test "a confirm asks for its reason, says when it is missing, and closes on save", %{
      conn: conn
    } do
      view = page(conn, show: "none")
      refute has_element?(view, "#sample-refund form")

      view |> element("[data-testid=sample-refund-open]") |> render_click()
      at_rest(view)

      assert has_element?(
               view,
               "[data-testid=sample-refund-save][form=sample-refund-form-1-form]"
             )

      assert view |> element("#sample-refund form") |> render_submit() =~ "is required"

      view
      |> element("#sample-refund form")
      |> render_submit(%{"form" => %{"reason" => "Broken"}})

      assert render(view) =~ "Broken"
    end

    test "import starts as a try and needs a link that starts with https", %{conn: conn} do
      view = page(conn, show: "none")
      view |> element("[data-testid=sample-io-open]") |> render_click()
      at_rest(view)
      form = &(element(view, "#commerce-samples-io-form form") |> render_change(&1))

      assert render(view) =~ "What the filters show, "
      refute render(view) =~ "The ticked rows"

      form.(%{"form" => %{"task" => "import", "source" => "link"}})
      submit = &(view |> element("#commerce-samples-io-form form") |> render_submit(&1))

      assert submit.(%{"form" => %{"task" => "import", "source" => "link", "link" => ""}}) =~
               "is required"

      assert submit.(%{
               "form" => %{
                 "task" => "import",
                 "source" => "link",
                 "link" => "javascript:alert(1)"
               }
             }) =~
               "starts with https"

      submit.(%{
        "form" => %{"task" => "import", "source" => "link", "link" => "https://a.test/rows.csv"}
      })

      assert render(view) =~ "try_first: true"
    end

    test "an export needs a column", %{conn: conn} do
      view = page(conn, show: "none")
      view |> element("[data-testid=sample-io-open]") |> render_click()
      at_rest(view)

      assert view
             |> element("#commerce-samples-io-form form")
             |> render_submit(%{"form" => %{"columns" => [""]}}) =~
               "Pick at least one column"
    end
  end
end
