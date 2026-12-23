# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ProductEditTest do
  # Not async: `localhost` is served from the node's site cache (`MishkaCommerce.ConnCase`).
  use MishkaCommerce.ConnCase, async: false

  import ExUnit.CaptureLog
  import MishkaCommerce.Test.Catalogue, except: [live: 2, live: 3, words: 2]
  import MishkaCommerce.Test.Stock, only: [stocked: 3]
  import MishkaCommerce.Test.World, except: [store: 1, store: 2]

  alias MishkaCmsCore.Runtime.Media
  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.Amount
  alias MishkaCommerce.Catalogue.{KeptEdit, Product, ProductSheet}
  alias MishkaCommerce.{Repo, Test}
  alias MishkaCommerce.Test.{Hooks, World}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.Draft

  @moduletag :store
  @products "/admin/dashboard/commerce/products"
  @form "#commerce-product-editor-form"
  @keeper ["admin:dashboard:commerce:catalogue", "admin:dashboard:commerce:stock"]

  setup %{store: store, site: site} do
    SettingsState.put(site.id, "site.languages", %{"value" => ["en", "fa"]})
    on_exit(fn -> SettingsState.delete(site.id, "site.languages") end)

    %{world: %{World.world() | here: :shop, stores: %{shop: store}}}
  end

  defp selling(world, name, opts),
    do: MishkaCommerce.Test.Catalogue.live(world, name, opts)

  defp new(conn) do
    {:ok, view, _html} = live(conn, @products <> "/new")
    ready(view)
  end

  defp edit(conn, world, name) do
    {:ok, view, _html} = live(conn, @products <> "/#{thing(world, name).id}/edit")
    ready(view)
  end

  defp ready(view) do
    at_rest(view)
    view
  end

  defp type(view, params) do
    view |> element(@form) |> render_change(%{"form" => params})
    ready(view)
  end

  defp texts(words, language \\ "en"), do: %{"texts" => %{language => words}}

  defp cells(view, key, cells), do: type(view, %{"draft" => %{"variants" => %{key => cells}}})

  defp save(view) do
    view |> form(@form) |> render_submit()
    ready(view)
  end

  defp press(view, selector) do
    view |> element(selector) |> render_click()
    ready(view)
  end

  defp op(view, op, params \\ %{}) do
    view
    |> element("#commerce-product-editor-apply")
    |> render_submit(Map.merge(%{"op" => op}, params))

    ready(view)
  end

  defp pick(view, field, text) do
    box = element(view, "#{@form} [phx-hook$=SearchSelect][id*=#{field}]")
    render_hook(box, "relation_focus", %{"filter" => field})
    render_hook(box, "relation_search", %{"filter" => field, "_search_#{field}" => text})
    render_hook(box, "relation_close_dropdown", %{"filter" => field})
    ready(view)
  end

  defp answer(view, params \\ %{}) do
    view |> element("[data-role=gervaz-question] form") |> render_submit(params)
    ready(view)
  end

  defp saved(site),
    do:
      Ash.read!(Product,
        tenant: site.id,
        authorize?: false,
        load: [:texts, :options, :variants, :photos]
      )

  defp saved_price(site) do
    [%{variants: [%{price: price}]}] = saved(site)
    Amount.plain(price)
  end

  defp left(view) do
    press(view, "[data-testid=commerce-editor-leave]")
    view |> element("[data-role=gervaz-question] form") |> render_submit()
    assert_redirect(view)
  end

  defp kept(view) do
    send(view.pid, :editor_keep)
    ready(view)
  end

  defp drawn(view) do
    html = view |> element("#{@form} #commerce-editor-drawn") |> render()
    [_all, to] = Regex.run(~r/&quot;to&quot;:&quot;([^&]+)&quot;/, html)
    render_hook(view, "look", %{"to" => to})
    to
  end

  defp looks_at(view) do
    html =
      view |> element("[id^=commerce-editor-look-]") |> render() |> String.replace("&#39;", "'")

    [_all, id] = Regex.run(~r/\[id='([^']+)'\]/, html)
    id
  end

  defp options(view) do
    view
    |> op("option_add")
    |> type(%{"draft" => %{"options" => %{"o1" => %{"name" => "Glaze"}}}})

    op(view, "value_add", %{"key" => "o1", "value" => "Oat, Moss"})
  end

  describe "a new product" do
    test "is a draft with a name and a price, and the page goes on with it", %{site: site} do
      view = new(admin_conn(site, @keeper))
      assert words(view, "commerce-page-head") =~ "Start with a name and a price"
      refute has_element?(view, "[data-testid=commerce-editor-unsaved]")

      view
      |> type(%{"draft" => texts(%{"name" => "Stoneware mug"})})
      |> cells("n1", %{"price" => "28", "stock" => "12"})

      assert words(view, "commerce-editor-unsaved") =~ "texts, variants"
      save(view)

      assert [%{status: :draft, variants: [%{price: price}], id: id}] = saved(site)
      assert price == Amount.of("USD", 28)
      assert_patch(view, "#{@products}/#{id}/edit?language=en")
      ready(view)
      assert words(view, "commerce-page-head") =~ "Edit Stoneware mug"
      assert has_element?(view, "[data-testid^=commerce-editor-stock-]", "12")
      refute has_element?(view, "[data-testid=commerce-editor-unsaved]")
      assert has_element?(view, "[data-role=gervaz-toast]", "created as a draft")
    end

    test "with nothing in it is not made, and says what to look at", %{site: site} do
      view = site |> admin_conn(@keeper) |> new() |> save()

      assert saved(site) == []
      assert words(view, "commerce-editor-problems") =~ "One thing needs a look"

      view |> element("[data-testid=commerce-editor-problems] button") |> render_click()
      assert render(ready(view)) =~ "commerce-product-editor-form_draft-en-name"
    end

    test "three options make their variants, each keeping what is typed", %{site: site} do
      view = site |> admin_conn(@keeper) |> new() |> cells("n1", %{"price" => "28"}) |> options()

      for {key, name, values} <- [{"o2", "Size", "S, M"}, {"o3", "Foot", "Flat, High"}] do
        view
        |> op("option_add")
        |> type(%{"draft" => %{"options" => %{key => %{"name" => name}}}})

        op(view, "value_add", %{"key" => key, "value" => values})
      end

      refute has_element?(view, "[data-testid=commerce-editor-option-add]")
      type(view, %{"draft" => texts(%{"name" => "Mug"})})
      op(view, "apply", %{"price" => "31", "cost" => "9.5"})
      save(view)

      assert [%{variants: variants, options: [_one, _two, _three]}] = saved(site)
      assert length(variants) == 8
      assert Enum.all?(variants, &(Amount.plain(&1.price) == "31.00"))
      assert Enum.all?(variants, &(Amount.plain(&1.cost) == "9.50"))
    end

    test "goes live with the save when it has all it needs, and stays a draft when not", %{
      site: site,
      world: world
    } do
      media =
        Ash.get!(MishkaCmsCore.Runtime.Media, picture(world), tenant: site.id, authorize?: false)

      view = new(admin_conn(site, @keeper))

      view
      |> type(%{"draft" => texts(%{"name" => "Mug"}), "status_to" => "live"})
      |> cells("n1", %{"price" => "5"})

      assert words(view, "commerce-editor-missing") =~ "photo"

      save(view)
      assert [%{status: :draft}] = saved(site)
      assert has_element?(ready(view), "[data-role=gervaz-toast]", "not live yet")

      op(view, "photo_add", %{"url" => media.relative_path})
      view |> type(%{"status_to" => "live"}) |> save()
      assert [%{status: :live, photos: [_photo]}] = saved(site)
    end

    test "a master on All stores picks the store first", %{conn: conn} do
      view = new(conn)
      assert has_element?(view, "[data-testid=commerce-editor-store-pick]")
      refute has_element?(view, @form)
    end
  end

  describe "a saved product" do
    test "is changed whole by one save, and survives a reload", %{site: site, world: world} do
      world = selling(world, :mug, price: 2800)
      conn = admin_conn(site, @keeper)
      view = edit(conn, world, :mug)
      [%{id: id}] = variants(world, :mug)

      view
      |> type(%{"type" => "Drinkware", "draft" => texts(%{"tagline" => "Hand thrown"})})
      |> cells(id, %{"price" => "30", "sku" => "KC-MUG"})
      |> save()

      assert has_element?(view, "[data-role=gervaz-toast]", "The site shows the new version")
      again = edit(conn, world, :mug)
      assert render(again) =~ "Hand thrown"
      assert render(again) =~ "KC-MUG"

      assert [%{status: :live, type: "Drinkware", variants: [%{id: ^id}]}] = saved(site)
      assert saved_price(site) == "30.00"
    end

    test "a variant taken away is asked about, and one with units in orders stays", %{
      site: site,
      world: world
    } do
      world =
        world
        |> draft(:mug,
          options: [%{name: "Glaze", values: ["Oat", "Moss"]}],
          variants: [
            %{option_values: %{"Glaze" => "Oat"}, price: 100},
            %{option_values: %{"Glaze" => "Moss"}, price: 100}
          ]
        )
        |> stocked(:mug, 3)

      view = edit(admin_conn(site, @keeper), world, :mug)
      [%{id: option}] = read(world, :mug, :options)

      op(view, "value_remove", %{"key" => option, "name" => "Moss"})
      assert has_element?(view, "[data-role=gervaz-question]", "variant away?")
      assert words(view, "commerce-editor-card-variants") =~ "2 now"

      answer(view)
      assert words(view, "commerce-editor-card-variants") =~ "1 now"
    end

    test "a cost its reader may not see is not in the page, and stays as it was", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug, variants: [%{price: 2800, cost: 951}])
      view = edit(admin_conn(site, @keeper), world, :mug)
      assert render(view) =~ "9.51"
    end

    test "texts are written side by side, and one that is missing stops nothing", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug)
      view = edit(admin_conn(site, @keeper), world, :mug)
      press(view, "[data-testid=commerce-editor-show-fa]")
      assert has_element?(view, "[data-language=fa]:not([hidden]) input[dir=rtl]")

      view |> type(%{"draft" => texts(%{"name" => "لیوان"}, "fa")}) |> save()
      [product] = saved(site)
      assert %{name: "لیوان", state: :draft} = Enum.find(product.texts, &(&1.language == "fa"))
    end

    test "a text nobody picked as a part refuses the save, and a pick takes its place", %{
      site: site,
      world: world
    } do
      world = world |> draft(:bowl) |> draft(:kit)
      view = edit(admin_conn(site, @keeper), world, :kit)
      bowl = variant(world, :bowl)

      pick(view, "add_part", "nothing like it")
      assert words(view, "commerce-editor-fold-set") =~ "is not in the list"
      save(view)
      assert words(view, "commerce-editor-problems") =~ "is not in the list"

      box = element(view, "#{@form} [phx-hook$=SearchSelect][id*=add_part]")
      render_hook(box, "relation_select", %{"filter" => "add_part", "id" => bowl.id})
      save(view)
      assert [_bowl] = read(world, :kit, :parts)
    end

    test "opens at the rule that a page names, when sold out", %{site: site, world: world} do
      world = draft(world, :mug)
      path = "#{@products}/#{thing(world, :mug).id}/edit?at=sold_out"
      {:ok, view, _html} = live(admin_conn(site, @keeper), path)
      assert drawn(ready(view)) == "commerce-product-editor-form_sold_out_way"

      view |> type(%{"sold_out_way" => "tell_me"}) |> save()
      assert [%{sold_out_way: :tell_me}] = saved(site)
    end

    test "opens at the weight that is missing", %{site: site, world: world} do
      world = selling(world, :mug, [])
      [%{id: id}] = variants(world, :mug)
      path = "#{@products}/#{thing(world, :mug).id}/edit?at=weight"
      {:ok, view, _html} = live(admin_conn(site, @keeper), path)

      weight = "commerce-product-editor-form_variants_grid-#{id}-grams"
      refute has_element?(view, "[id^=commerce-editor-look-]")
      assert drawn(ready(view)) == weight
      assert looks_at(view) == weight
      assert has_element?(view, "input[id='#{looks_at(view)}']")
    end

    test "opens on the language it was asked for", %{site: site, world: world} do
      world = draft(world, :mug)
      path = "#{@products}/#{thing(world, :mug).id}/edit?language=fa"
      {:ok, view, _html} = live(admin_conn(site, @keeper), path)

      assert has_element?(
               ready(view),
               "[data-testid=commerce-editor-show-fa][aria-pressed=true]"
             )
    end

    test "is deleted once its name is typed", %{site: site, world: world} do
      world = draft(world, :mug)
      view = edit(admin_conn(site, @keeper), world, :mug)
      press(view, "[data-testid=commerce-editor-delete]")

      name =
        view
        |> words("commerce-page-head")
        |> then(&Regex.run(~r/Edit (Mug \d+)/, &1))
        |> List.last()

      view |> element("[data-role=gervaz-question] form") |> render_change(%{"answer" => name})
      view |> element("[data-role=gervaz-question] form") |> render_submit(%{"answer" => name})
      assert_redirect(view)
      assert saved(site) == []
    end

    test "of another store is not here", %{site: site, world: world} do
      _theirs = draft(world, :mug)

      {:ok, view, _html} =
        live(admin_conn(site, @keeper), "#{@products}/#{Ash.UUIDv7.generate()}/edit")

      assert has_element?(view, "[data-testid=commerce-editor-gone]")
    end
  end

  describe "the Undo of a save" do
    test "writes the product as it was before", %{site: site, world: world} do
      world = selling(world, :mug, price: 2800)
      view = edit(admin_conn(site, @keeper), world, :mug)
      [%{id: id}] = variants(world, :mug)

      view
      |> type(%{"type" => "Drinkware", "draft" => texts(%{"tagline" => "Hand thrown"})})
      |> cells(id, %{"price" => "30"})
      |> save()

      assert has_element?(view, "[data-role=gervaz-toast] a", "Open the product")
      press(view, "[phx-click=gervaz_toast_undo]")

      assert has_element?(view, "[data-role=gervaz-toast]", "The save is taken back.")
      refute render(view) =~ "Hand thrown"
      assert [%{type: nil, variants: [%{id: ^id}]} = now] = saved(site)
      assert saved_price(site) == "28.00"
      refute Enum.any?(now.texts, & &1.tagline)
    end

    test "stays away from what somebody saved since", %{site: site, world: world} do
      world = draft(world, :mug)
      view = edit(admin_conn(site, @keeper), world, :mug)
      view |> type(%{"type" => "Drinkware"}) |> save()

      other = edit(admin_conn(site, @keeper), world, :mug)
      other |> type(%{"type" => "Cups"}) |> save()

      view |> ready() |> press("[phx-click=gervaz_toast_undo]")
      assert has_element?(view, "[data-role=gervaz-toast]", "Somebody changed this product since")
      assert [%{type: "Cups"}] = saved(site)
    end

    test "is not offered when a variant went with the save", %{site: site, world: world} do
      world =
        draft(world, :mug,
          options: [%{name: "Glaze", values: ["Oat", "Moss"]}],
          variants: [
            %{option_values: %{"Glaze" => "Oat"}, price: 100},
            %{option_values: %{"Glaze" => "Moss"}, price: 100}
          ]
        )

      view = edit(admin_conn(site, @keeper), world, :mug)
      [%{id: option}] = read(world, :mug, :options)
      view |> op("value_remove", %{"key" => option, "name" => "Moss"}) |> answer() |> save()

      assert has_element?(view, "[data-role=gervaz-toast] a", "Open the product")
      refute has_element?(view, "[phx-click=gervaz_toast_undo]")
    end
  end

  describe "what a product looks like" do
    @glaze [%{name: "Glaze", values: ["Oat", "Moss"], looks: %{"Moss" => %{color: "#8f9f7c"}}}]

    defp glazed(world, facts \\ []),
      do: selling(world, :mug, [price: 2800, options: @glaze] ++ facts)

    defp options_of(site) do
      [%{options: [option]}] = saved(site)
      option
    end

    defp colour(view, option, value, cells) do
      type(view, %{
        "draft" => %{"options" => %{option => %{"looks" => %{Draft.posted_as(value) => cells}}}}
      })
    end

    test "each value gets a colour, typed, picked or pressed, and the rows show it before the save",
         %{
           site: site,
           world: world
         } do
      world = glazed(world)
      %{id: key} = options_of(site)
      view = edit(admin_conn(site, @keeper), world, :mug)
      assert has_element?(view, "[data-testid=commerce-editor-variants] [style*='#8f9f7c']")

      colour(view, key, "Oat", %{"text" => "E6DCC8"})
      assert has_element?(view, "[data-testid=commerce-editor-variants] [style*='#e6dcc8']")
      assert words(view, "commerce-editor-unsaved") =~ "options"

      colour(view, key, "Moss", %{"text" => "#8f9f7c", "drawn" => "#8f9f7c", "pick" => "#343846"})
      save(view)

      assert options_of(site).looks == %{
               "Oat" => %{"color" => "#e6dcc8"},
               "Moss" => %{"color" => "#343846"}
             }

      colour(view, key, "Moss", %{"text" => "#343846", "held" => "#343846", "choice" => "none"})
      save(view)
      assert options_of(site).looks == %{"Oat" => %{"color" => "#e6dcc8"}}

      press(view, "[phx-click=gervaz_toast_undo]")
      assert options_of(site).looks["Moss"] == %{"color" => "#343846"}
    end

    test "what is no colour is said at its option, and never drawn", %{site: site, world: world} do
      world = glazed(world)
      %{id: key} = options_of(site)
      view = edit(admin_conn(site, @keeper), world, :mug)
      colour(view, key, "Oat", %{"text" => "red;x:url(1)"})
      assert view |> render() |> unmarked() =~ "The colour of Oat: six digits, such as #8f9f7c."
      refute has_element?(view, "[style*='red;x']")
      save(view)
      assert options_of(site).looks == %{"Moss" => %{"color" => "#8f9f7c"}}
    end

    test "a value called by another name keeps its colour, its variant and its stock", %{
      site: site,
      world: world
    } do
      world = world |> glazed() |> stocked({:mug, %{"Glaze" => "Moss"}}, 7)
      %{id: key} = options_of(site)
      %{id: moss} = variant(world, :mug, %{"Glaze" => "Moss"})
      view = edit(admin_conn(site, @keeper), world, :mug)
      name = "[data-testid=commerce-editor-look-#{key}-1] input[phx-blur]"

      view |> element(name) |> render_blur(%{"value" => "Oat"})
      assert has_element?(ready(view), "#{name}[value=Moss]")

      view |> element(name) |> render_blur(%{"value" => " Forest / green "})
      view |> element(name) |> render_keydown(%{"key" => "Enter", "value" => " Forest  green "})
      refute view |> ready() |> element(name) |> render() =~ "-empty"
      view |> element(name) |> render_blur(%{"value" => " Forest  green "})
      save(view)

      assert %{values: ["Oat", "Forest green"], looks: looks} = options_of(site)
      assert looks == %{"Forest green" => %{"color" => "#8f9f7c"}}
      assert %{id: ^moss} = variant(world, :mug, %{"Glaze" => "Forest green"})
    end

    test "an option and its values are called in the language that is shown", %{
      site: site,
      world: world
    } do
      world = glazed(world)
      %{id: key} = options_of(site)
      view = edit(admin_conn(site, @keeper), world, :mug)
      box = "[data-testid=commerce-editor-option-words-#{key}-fa]"
      shows = "[data-testid=commerce-editor-show-fa]"
      assert has_element?(view, "#{box}[hidden]")

      press(view, shows)
      assert has_element?(view, "#{box}:not([hidden])")
      assert words(view, "commerce-editor-show-fa") =~ "3 missing"

      moss = Draft.posted_as("Moss")
      oat = Draft.posted_as("Oat")
      typed = %{"name" => "لعاب", "values" => %{moss => " خزه ", oat => ""}}
      type(view, %{"draft" => %{"options" => %{key => %{"words" => %{"fa" => typed}}}}})
      assert words(view, "commerce-editor-show-fa") =~ "3 missing"
      typed = put_in(typed, ["values", oat], "جو")
      type(view, %{"draft" => %{"options" => %{key => %{"words" => %{"fa" => typed}}}}})
      assert words(view, "commerce-editor-show-fa") =~ "2 missing"

      name = "[data-testid=commerce-editor-look-#{key}-1] input[phx-blur]"
      view |> element(name) |> render_blur(%{"value" => "Forest"})
      save(view)

      assert %{name: "Glaze", values: ["Oat", "Forest"], texts: [text]} = options_of(site)

      assert text == %{
               "language" => "fa",
               "name" => "لعاب",
               "values" => %{"Oat" => "جو", "Forest" => "خزه"}
             }
    end

    test "a value has a picture of the library, and gives it back", %{site: site, world: world} do
      world = glazed(world)
      %{id: key} = options_of(site)
      media = Ash.get!(Media, picture(world), tenant: site.id, authorize?: false)
      view = edit(admin_conn(site, @keeper), world, :mug)
      given = %{"key" => key, "name" => "Oat", "url" => "/" <> media.relative_path}
      op(view, "value_picture", given)
      save(view)
      assert options_of(site).looks["Oat"] == %{"media_id" => media.id}

      press(view, "[data-testid=commerce-editor-look-#{key}-0] [phx-value-op=value_bare]")
      save(view)
      refute options_of(site).looks["Oat"]
    end

    test "the product has a colour and an icon of its own, and Undo takes them back", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug, photos: [])
      view = edit(admin_conn(site, @keeper), world, :mug)
      type(view, %{"color" => %{"text" => "#343846"}, "icon" => "cup"})
      assert has_element?(view, "[data-testid=commerce-editor-tile] [style*='#343846']")
      save(view)
      assert [%{color: "#343846", icon: "cup"}] = saved(site)

      press(view, "[phx-click=gervaz_toast_undo]")
      assert [%{color: nil, icon: nil}] = saved(site)
    end

    test "two people who colour two values both keep theirs", %{site: site, world: world} do
      world = glazed(world)
      %{id: key} = options_of(site)
      [ana, ben] = for _person <- 1..2, do: site |> admin_conn(@keeper) |> edit(world, :mug)
      colour(ben, key, "Moss", %{"text" => "#343846"})
      ana |> colour(key, "Oat", %{"text" => "#e6dcc8"}) |> save()
      save(ben)
      if options_of(site).looks["Moss"]["color"] != "#343846", do: save(ben)

      assert options_of(site).looks == %{
               "Oat" => %{"color" => "#e6dcc8"},
               "Moss" => %{"color" => "#343846"}
             }
    end
  end

  describe "the keyboard" do
    test "goes to the name of a new option, and back when it is taken away", %{site: site} do
      view = site |> admin_conn(@keeper) |> new() |> op("option_add")
      assert looks_at(view) == "commerce-product-editor-form_variants_grid-o1"

      assert has_element?(view, "input[id='#{looks_at(view)}'][aria-label='Name of the option']")
      assert has_element?(view, "[aria-label='Take this option away']")
      assert has_element?(view, "[aria-label='A new value for this option']")

      op(view, "option_add")
      op(view, "option_remove", %{"key" => "o2"})
      assert looks_at(view) == "commerce-product-editor-form_variants_grid-o1"

      op(view, "option_remove", %{"key" => "o1"})
      assert looks_at(view) == "commerce-editor-option-add"
      assert has_element?(view, "button#commerce-editor-option-add")
    end

    test "goes to what stopped a save", %{site: site} do
      view = site |> admin_conn(@keeper) |> new() |> type(%{"type" => "Cups"}) |> save()
      assert looks_at(view) == "commerce-editor-problems"
      assert has_element?(view, "#commerce-editor-problems[tabindex='-1']")
    end
  end

  test "a price over the most a price can be is said in money, and not saved", %{
    site: site,
    world: world
  } do
    world = selling(world, :mug, price: 2800)
    [%{id: id}] = variants(world, :mug)

    view =
      site
      |> admin_conn(@keeper)
      |> edit(world, :mug)
      |> cells(id, %{"price" => "1000000000000.01"})
      |> save()

    assert words(view, "commerce-editor-variants") =~ "At most $1,000,000,000,000.00."
    assert saved_price(site) == "28.00"
  end

  describe "nothing typed is lost" do
    test "an offer nobody answered stays while something else is typed", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug)
      conn = admin_conn(site, @keeper)
      typed = fn view, words -> type(view, %{"draft" => texts(%{"tagline" => words})}) end

      conn |> edit(world, :mug) |> typed.("The first line") |> left()
      conn |> edit(world, :mug) |> typed.("The second line") |> left()

      view = edit(conn, world, :mug)
      press(view, "[data-testid=commerce-editor-bring-back]")
      assert render(view) =~ "The second line"
      press(view, "[data-testid=commerce-editor-bring-back]")
      assert render(view) =~ "The first line"
    end

    test "a discard throws away this visit's typing, not the older offer", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug)
      conn = admin_conn(site, @keeper)
      typed = fn view, words -> type(view, %{"draft" => texts(%{"tagline" => words})}) end

      conn |> edit(world, :mug) |> typed.("The first line") |> left()
      view = conn |> edit(world, :mug) |> typed.("The second line") |> kept()
      press(view, "[data-testid=commerce-editor-discard]")
      answer(view)

      again = edit(conn, world, :mug)
      press(again, "[data-testid=commerce-editor-bring-back]")
      assert render(again) =~ "The first line"
      refute has_element?(again, "[data-testid=commerce-editor-kept]")
    end

    test "throwing the offer away leaves what is typed now", %{site: site, world: world} do
      world = draft(world, :mug)
      conn = admin_conn(site, @keeper)
      typed = fn view, words -> type(view, %{"draft" => texts(%{"tagline" => words})}) end

      conn |> edit(world, :mug) |> typed.("The first line") |> left()
      view = conn |> edit(world, :mug) |> typed.("The second line") |> kept()
      press(view, "[data-testid=commerce-editor-kept-away]")
      assert render(view) =~ "The second line"

      again = edit(conn, world, :mug)
      press(again, "[data-testid=commerce-editor-bring-back]")
      assert render(again) =~ "The second line"
      refute has_element?(again, "[data-testid=commerce-editor-kept]")
    end

    test "leaving a changed form asks, and the next visit offers it back", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug)
      conn = admin_conn(site, @keeper)
      view = conn |> edit(world, :mug) |> type(%{"draft" => texts(%{"tagline" => "Half a line"})})

      press(view, "[data-testid=commerce-editor-leave]")
      assert has_element?(view, "[data-role=gervaz-question]", "Leave without saving?")
      view |> element("[data-role=gervaz-question] form") |> render_submit()
      assert_redirect(view)

      again = edit(conn, world, :mug)
      refute render(again) =~ "Half a line"
      press(again, "[data-testid=commerce-editor-bring-back]")
      assert render(again) =~ "Half a line"
      save(again)
      assert [%{texts: texts}] = saved(site)
      assert Enum.any?(texts, &(&1.tagline == "Half a line"))
      assert Ash.read!(KeptEdit, tenant: site.id, authorize?: false) == []
    end

    test "typing on past an offer, while somebody else saves, keeps both and leaves the offer alone",
         %{
           site: site,
           world: world
         } do
      world = draft(world, :mug)
      conn = admin_conn(site, @keeper)
      kept = fn -> Ash.read!(KeptEdit, tenant: site.id, authorize?: false) end

      first =
        conn |> edit(world, :mug) |> type(%{"draft" => texts(%{"tagline" => "Half a line"})})

      send(first.pid, :editor_keep)
      at_rest(first)

      again =
        conn |> edit(world, :mug) |> type(%{"draft" => texts(%{"tagline" => "Something new"})})

      MishkaCommerce.update_product!(hd(saved(site)), %{type: "Theirs"},
        tenant: site.id,
        authorize?: false
      )

      ready(again)
      save(again)
      assert words(again, "commerce-editor-problems") =~ "Somebody else saved this"
      send(again.pid, :editor_keep)
      at_rest(again)
      assert [%{params: now}] = kept.()
      assert inspect(now) =~ "Something new"

      save(again)
      assert [%{type: "Theirs", texts: texts}] = saved(site)
      assert Enum.any?(texts, &(&1.tagline == "Something new"))
      assert [%{params: offer}] = kept.()
      assert inspect(offer) =~ "Half a line"
      refute inspect(offer) =~ "Something new"
    end

    test "a page whose product was deleted while somebody typed stays, and says what is not kept",
         %{
           site: site,
           world: world
         } do
      world = draft(world, :mug)
      %{id: id} = thing(world, :mug)
      open = fn -> site |> admin_conn(@keeper) |> edit(world, :mug) end
      heard = type(open.(), %{"draft" => texts(%{"tagline" => "Half a line"})})
      behind = type(open.(), %{"draft" => texts(%{"tagline" => "Half a line"})})

      Repo.query!("DELETE FROM mishka_commerce_products WHERE id = $1", [Ecto.UUID.dump!(id)])

      log =
        capture_log(fn ->
          send(behind.pid, :editor_keep)
          assert at_rest(behind) =~ "is not kept"
        end)

      assert log =~ "keeping what was typed in the product editor failed"
      refute log =~ "Half a line"

      send(heard.pid, {:commerce, "products", :deleted, %{id: id, site_id: site.id}})
      at_rest(heard)
      send(heard.pid, :editor_keep)
      at_rest(heard)
      assert has_element?(heard, "[data-testid=commerce-editor-gone]")
    end

    test "a key typed for a plugin's kind is in no kept row, no event and no log, and is asked for again",
         %{
           site: site,
           store: store
         } do
      Test.plug_in(store, MishkaCommerce.Test.Kinds.License)
      conn = admin_conn(site, @keeper)
      typed = %{"password_fields" => %{"api_key" => "sk_first_9431"}, "seats" => "7"}
      of_variant = %{"password_fields" => %{"api_key" => "sk_second_9431"}, "seats" => "8"}

      log =
        capture_log([level: :debug], fn ->
          view =
            conn |> new() |> type(%{"kind" => "license", "draft" => texts(%{"name" => "Pro"})})

          view
          |> type(%{"kind_data" => typed})
          |> cells("n1", %{"price" => "50", "kind" => of_variant})

          send(view.pid, :editor_keep)
          ready(view)
          refute render(view) =~ "_9431"

          # Only the browser holds a secret, so the save posts it again.
          rows = %{"variants" => %{"n1" => %{"kind" => of_variant}}}

          view
          |> element(@form)
          |> render_submit(%{"form" => %{"kind_data" => typed, "draft" => rows}})

          assert words(ready(view), "commerce-editor-problems") =~
                   "cannot hold a key or a password"

          assert saved(site) == []
        end)

      refute log =~ "_9431"

      raw = Repo.query!("SELECT params::text FROM mishka_commerce_kept_edits", []).rows
      assert [[kept]] = raw
      assert kept =~ "license"
      refute kept =~ "_9431"

      assert [[0]] =
               Repo.query!(
                 "SELECT count(*) FROM mishka_commerce_event_logs e WHERE strpos(e::text, '_9431') > 0",
                 []
               ).rows

      again = new(conn)
      refute has_element?(again, "[data-testid=commerce-editor-retype]")
      press(again, "[data-testid=commerce-editor-bring-back]")
      assert words(again, "commerce-editor-retype") =~ "Type the key or password again"
      assert has_element?(again, "[name='form[kind_data][seats]'][value='7']")
    end

    test "discard asks, and goes back to what is saved", %{site: site, world: world} do
      world = draft(world, :mug)

      view =
        site
        |> admin_conn(@keeper)
        |> edit(world, :mug)
        |> type(%{"draft" => texts(%{"tagline" => "Half"})})

      press(view, "[data-testid=commerce-editor-discard]")
      view |> answer() |> ready()
      refute render(view) =~ "Half"
      refute has_element?(view, "[data-testid=commerce-editor-unsaved]")
    end

    test "what somebody else saved meanwhile is taken in, and what was typed stays", %{
      site: site,
      world: world
    } do
      world = draft(world, :mug)

      view =
        site
        |> admin_conn(@keeper)
        |> edit(world, :mug)
        |> type(%{"draft" => texts(%{"tagline" => "Mine"})})

      {:ok, product} =
        ProductSheet.read(
          thing(world, :mug).id,
          MishkaCommerce.Test.actor(%{site: site}, @keeper)
        )

      MishkaCommerce.update_product!(product, %{type: "Theirs"},
        tenant: site.id,
        authorize?: false
      )

      ready(view)
      assert has_element?(view, "[data-testid=commerce-editor-newer]")

      save(view)
      assert words(view, "commerce-editor-problems") =~ "Somebody else saved this"
      assert render(view) =~ "Mine"
      save(view)
      assert [%{type: "Theirs", texts: texts}] = saved(site)
      assert Enum.any?(texts, &(&1.tagline == "Mine"))
    end
  end

  test "a price two people changed says what the other one saved, before it is written over", %{
    site: site,
    world: world
  } do
    world = selling(world, :mug, price: 1200)
    [ana, ben] = for _person <- 1..2, do: site |> admin_conn(@keeper) |> edit(world, :mug)
    [%{variants: [%{id: key}]}] = saved(site)

    cells(ben, key, %{"price" => "10.00"})
    ana |> cells(key, %{"price" => "15.00"}) |> save()
    said = ben |> save() |> render() |> unmarked()
    assert said =~ "Somebody changed this to “15.00” meanwhile. Save again to keep yours."
    assert saved_price(site) == "15.00"

    save(ben)
    assert saved_price(site) == "10.00"
  end

  describe "for each store, person and plugin" do
    test "somebody without the right is turned away", %{site: site} do
      conn = admin_conn(site, ["admin:dashboard:commerce:order"])
      assert {:error, {:redirect, _to}} = live(conn, @products <> "/new")
    end

    test "first units are asked of who may count them alone", %{site: site} do
      stock = "input[name='form[draft][variants][n1][stock]']"
      assert site |> admin_conn(@keeper) |> new() |> has_element?(stock)
      refute site |> admin_conn([hd(@keeper)]) |> new() |> has_element?(stock)
    end

    test "a store in yen takes a price without decimals", %{site: site, world: world} do
      MishkaCommerce.change_store_currency!(profile(world), %{currency: "JPY"},
        tenant: site.id,
        authorize?: false
      )

      view = new(admin_conn(site, @keeper))
      type(view, %{"draft" => texts(%{"name" => "Whisk"})})
      view |> cells("n1", %{"price" => "2800.50"}) |> save()
      assert saved(site) == []
      assert has_element?(view, "[data-testid=commerce-editor-problems]")

      view |> cells("n1", %{"price" => "2800"}) |> save()
      assert saved_price(site) == "2800"
    end

    test "a plugin has a section in each place, of a new product and of a saved one", %{
      site: site,
      store: store,
      world: world
    } do
      hooks = [Hooks.EditSection, Hooks.EditSet, Hooks.EditRelated, Hooks.EditSoldOut]
      Enum.each(hooks, &Test.plug_in(store, &1))
      conn = admin_conn(site, @keeper)
      world = draft(world, :mug)

      for {view, said} <- [{new(conn), "a new one"}, {edit(conn, world, :mug), "Engraving of it"}],
          key <- ["edit_section", "edit_set", "edit_related", "edit_sold_out"],
          do: assert(has_element?(ready(view), "[data-testid='test.#{key}']", said))
    end

    test "the settings of a plugin's kind show for that kind alone, and are saved", %{
      site: site,
      store: store
    } do
      Test.plug_in(store, MishkaCommerce.Test.Kinds.Voucher)
      view = new(admin_conn(site, @keeper))
      months = "[name='form[kind_data][valid_months]']"
      refute has_element?(view, months)

      type(view, %{"kind" => "voucher", "draft" => texts(%{"name" => "Gift"})})
      assert has_element?(view, months)
      refute has_element?(view, "[data-testid=commerce-editor-fold-stock]")

      view
      |> type(%{"kind_data" => %{"valid_months" => "6"}})
      |> cells("n1", %{"price" => "50"})
      |> save()

      assert [%{kind: "voucher", kind_data: %{"valid_months" => 6}}] = saved(site)
    end
  end
end
