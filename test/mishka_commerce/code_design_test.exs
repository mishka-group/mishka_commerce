# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.CodeDesignTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Reads the code of `lib/` for faults against the mishka-code-design skill that Credo does not see. Each message says
  what to do. An exception is named here with its reason, and one that is no longer needed fails too.
  """

  alias Ash.Domain.Info, as: Domain
  alias Ash.Resource.Info, as: Resource
  alias MishkaGervaz.Helpers

  @asks_itself %{
    "lib/mishka_commerce/buyers/segments.ex" => "a job tells of many customers who moved at once",
    "lib/mishka_commerce/carts/goods.ex" =>
      "the plugin may change the price of a line, which is read back each time a cart is priced",
    "lib/mishka_commerce/carts/paying.ex" =>
      "it asks before the lock on the cart, about a sum that is written nowhere yet",
    "lib/mishka_commerce/delivery/__changes/labelled.ex" =>
      "a job that is refused keeps the reason on its parcel, where an error would be tried again",
    "lib/mishka_commerce/io/exporting.ex" =>
      "the plugin may change the rows of a file, which are written nowhere else",
    "lib/mishka_commerce/io/importing.ex" =>
      "the plugin may change the cells of a row, before any action knows what it is",
    "lib/mishka_commerce/orders/giving_back.ex" =>
      "the money went outside any action, so what left is told once it was counted",
    "lib/mishka_commerce/mail/sending.ex" =>
      "the plugin may change the words of an email, outside the transaction that hands it over",
    "lib/mishka_commerce/offers/offers.ex" =>
      "the plugin may change the amount, which is read back",
    "lib/mishka_commerce/pay/pay.ex" => "money that is not ours yet has no action to tell it",
    "lib/mishka_commerce/pay/tax.ex" => "the plugin may change the lines, which are read back",
    "lib/mishka_commerce/plugins.ex" =>
      "a switch is a setting of the core, which has no action of ours",
    "lib/mishka_commerce/resources/__changes/ask.ex" => "the shared change",
    "lib/mishka_commerce/resources/__changes/tell.ex" => "the shared change",
    "lib/mishka_commerce/storefront/listing.ex" =>
      "the plugin may change the words of a search, which is no action",
    "lib/mishka_commerce/storefront/shown.ex" =>
      "it asks of a read, for each product a visitor gets"
  }

  @structs %{
    "lib/mishka_commerce/__helpers/secret.ex" => "it must not print or travel, and has no rules"
  }

  @maps %{
    {MishkaCommerce.Carts.Cart, :custom} => "a plugin's own, as in the snapshot it goes into",
    {MishkaCommerce.Carts.Cart, :ship_to} =>
      "a `Carts.Snapshot.Place` as far as it is written, by `Carts.Form`, which checks each field",
    {MishkaCommerce.Carts.Cart, :tax} => "`Pay.TaxAnswer`, dumped and read back by its own shape",
    {MishkaCommerce.Carts.CartLine, :custom} => "a plugin's own, as in the snapshot it goes into",
    {MishkaCommerce.Buyers.Customer, :custom} => "the admin's own fields: a schema as data (#56)",
    {MishkaCommerce.Buyers.Segment, :conditions} =>
      "`Condition.builder/1` with the fields of the store",
    {MishkaCommerce.Io.Run, :filters} =>
      "the filters of a list as its page sent them, read by the table of the list (`Io.Shown`)",
    {MishkaCommerce.Custom.FieldsForm, :custom} =>
      "a form with no table: `Changes.SaveIntoRecord` gives it to the record, which checks each value",
    {MishkaCommerce.Custom.Rule, :conditions} =>
      "`Condition.builder/1` with what its event can ask, by `Validations.Parts`",
    {MishkaCommerce.Custom.Rule, :steps} =>
      "`Condition.builder/1` with what its event can do, by `Validations.Parts`",
    {MishkaCommerce.Custom.RuleRun, :conditions} => "those of its rule, as they were",
    {MishkaCommerce.Custom.RuleRun, :steps} => "those of its rule, as they were",
    {MishkaCommerce.Delivery.PackForm, :units} =>
      "a form with no table: `Delivery.Changes.Packed` checks each count",
    {MishkaCommerce.Delivery.PickRow, :look} => "read of an order's line, which keeps it",
    {MishkaCommerce.Delivery.ShipmentLine, :look} => "a copy of the order's line",
    {MishkaCommerce.Returns.AskForm, :units} =>
      "a form with no table: `Returns.Changes.Asked` checks each count",
    {MishkaCommerce.Returns.ReturnLine, :look} => "a copy of the order's line",
    {MishkaCommerce.Delivery.ToSend, :delivery} => "read of the order, which keeps its shape",
    {MishkaCommerce.Delivery.ToSend, :ship_to} => "read of the order, which keeps its shape",
    {MishkaCommerce.Extend.Happening, :facts} =>
      "what `Outward.of/2` wrote, which differs by event and is only read back",
    {MishkaCommerce.Extend.WebhookDelivery, :facts} => "a copy of the happening's",
    {MishkaCommerce.Extend.PluginSettings, :values} =>
      "the struct its plugin named, asked by `Validations.FittingSettings`",
    {MishkaCommerce.Mail.Letter, :words} =>
      "its names are the words in braces a plugin gives, each a text (`Mail.post/3`)",
    {MishkaCommerce.Orders.ChangeForm, :units} =>
      "a form with no table: `Orders.Changing` checks each count",
    {MishkaCommerce.Orders.Order, :custom} => "the admin's own fields: a schema as data (#56)",
    {MishkaCommerce.Orders.OrderLine, :custom} =>
      "the admin's own fields: a schema as data (#56)",
    {MishkaCommerce.Orders.OrderLine, :look} => "`Catalogue.Look.keep/1`",
    {MishkaCommerce.Orders.OrderLine, :option_values} => "its names are the product's options",
    {MishkaCommerce.Orders.OrderLine, :product_data} =>
      "a copy of what the kind's own module wrote",
    {MishkaCommerce.Orders.OrderLine, :variant_data} =>
      "a copy of what the kind's own module wrote",
    {MishkaCommerce.Pay.Checkout, :snapshot} => "`Carts.Snapshot.builder/1`",
    {MishkaCommerce.Catalogue.KeptEdit, :params} =>
      "the raw fields of a form, which reads them again",
    {MishkaCommerce.Catalogue.Product, :custom} =>
      "the admin's own fields: a schema as data (#56)",
    {MishkaCommerce.Catalogue.Collection, :custom} =>
      "the admin's own fields: a schema as data (#56)",
    {MishkaCommerce.Catalogue.Variant, :custom} =>
      "the admin's own fields: a schema as data (#56)",
    {MishkaCommerce.Custom.TypeRecord, :values} =>
      "the fields of its type: a schema as data (#56)",
    {MishkaCommerce.Catalogue.Collection, :rules} =>
      "`Condition.builder/1` with the fields of the store",
    {MishkaCommerce.Catalogue.MenuEntry, :rules} => "the same column, read for the menu alone",
    {MishkaCommerce.Catalogue.RuleForm, :rules} =>
      "a form with no table: the collection's own action checks them",
    {MishkaCommerce.Catalogue.Product, :kind_data} =>
      "the kind's own module, through `Kinds.cast/4`",
    {MishkaCommerce.Catalogue.Variant, :kind_data} =>
      "the kind's own module, through `Kinds.cast/4`",
    {MishkaCommerce.Catalogue.Variant, :option_values} => "its names are the product's options",
    {MishkaCommerce.Delivery.ShippingRate, :data} => "the kind's own module, through `Priced`",
    {MishkaCommerce.Offers.Discount, :data} => "the kind's own module, through `Gives`",
    {MishkaCommerce.Pay.Connection, :live_keys} => "the provider's own module, sealed",
    {MishkaCommerce.Pay.Connection, :test_keys} => "the provider's own module, sealed",
    {MishkaCommerce.Stock.Shelf, :option_values} => "read only: the variant's",
    {MishkaCommerce.Storefront.ProductFeed, :examples} =>
      "written by the job that builds the feed, from no input",
    {MishkaCommerce.Storefront.ProductFeed, :left_out} => "its names are the reasons a feed gives"
  }

  @makes %{"lib/mishka_commerce/amount.ex" => "it checks the text first"}

  # Names an amount shares with a text, a number or a list elsewhere.
  @not_names [:amount, :given, :least, :more, :most]

  @languages ~w(ar bn cs da de el en es fa fi fr he hi hu id it ja ko nl no pl pt ro ru sv th tr uk ur vi zh)

  # Two words beside each other, or six signs of a writing that puts no space between them.
  @foreign ~r/(?:(?!\p{Latin})\p{L}\p{M}*){2,}[\s\x{200C}،]+(?:(?!\p{Latin})\p{L}\p{M}*){2,}|[\p{Han}\p{Hiragana}\p{Katakana}]{6,}/u

  @translated "write the text in English alone, since the site translates it. What a visitor reads is a key of `Storefront.Words`, translated on " <>
                "the CMS page Translations; what an admin reads is `gettext`, translated in the catalogue of the site by its " <>
                "`mix mishka_cms_core.gettext.collect` (ADR 0060)"

  @sample_texts %{
    "lib/mishka_commerce/catalogue/samples.ex" =>
      "the options of the products of the sample shops",
    "lib/mishka_commerce/storefront/search_functions.ex" =>
      "what PostgreSQL calls the stems of each language"
  }

  @rounds %{"lib/mishka_commerce/amount.ex" => "the one place that says half up"}

  # Their maps are declared by AshEvents and by mishka_pay.
  @brought [MishkaCommerce.EventLog, MishkaCommerce.Pay.OfflinePayment]

  # How many comments still stand above a `defp`, by file, from before the check.
  @left "test/mishka_commerce/code_design_left.txt"

  setup_all do
    %{code: for(file <- Path.wildcard("lib/**/*.ex"), do: {file, parsed(File.read!(file))})}
  end

  test "a telemetry event is [:mishka_cms, :commerce_<area>, ...]", %{code: code} do
    wrong = found(code, &event/1)
    assert wrong == [], "Begin the event with [:mishka_cms, :commerce_<area>]: #{said(wrong)}"
  end

  test "an action asks and tells with the shared changes", %{code: code} do
    agrees(found(code, &asks/1), @asks_itself, "use `Resources.Changes.Ask` or `.Tell`")
  end

  test "a shape is a guarded_struct", %{code: code} do
    agrees(found(code, &handmade/1), @structs, "make it a `guardedstruct`")
  end

  test "a page reads and writes through a domain, as the person who looks", %{code: code} do
    lines = Enum.filter(found(code, &behind/1), &(&1 =~ "lib/mishka_commerce_web/"))

    assert lines == [],
           "Read through an action with `Helpers.Reader.opts/1`, without Ecto.Query or " <>
             "`authorize?: false`: #{said(lines)}"
  end

  test "each needed field has its own validation", %{code: code} do
    wrong = found(code, &many_needed/1)

    assert wrong == [],
           "`present/1` of a list says it of every field in it, the filled ones too. Write " <>
             "`for field <- fields, do: validate(present(field), message: @needed)`: #{said(wrong)}"
  end

  test "a query taken from Ash names its store", %{code: code} do
    wrong = found(code, &of_every_store/1)

    assert wrong == [],
           "A tenant narrows only what an action reads. Add `site_id == ^site_id` to the filter, in the function that " <>
             "takes the query, and a test with two stores: #{said(wrong)}"
  end

  test "a task of a page speaks the language of who reads it", %{code: code} do
    wrong = found(code, &speechless/1)

    assert wrong == [],
           "LiveView's own `start_async` leaves the language behind. Write " <>
             "`MishkaGervaz.Messages.start_async`: #{said(wrong)}"
  end

  test "no text is brought in another language than English", %{code: code} do
    texts = for {file, ast} <- code, do: {file, without_docs(ast)}
    agrees(found(texts, &foreign?/1), @sample_texts, @translated)

    drawn = for file <- Path.wildcard("lib/**/*.heex"), File.read!(file) =~ @foreign, do: file

    brought =
      for file <- brought_files(), text = File.read!(file), foreign_file?(file, text), do: file

    assert drawn ++ brought == [], "#{@translated}: #{said(drawn ++ brought)}"
  end

  test "a text in another language is seen, and a letter, a list of codes and a doc are not" do
    for bad <- [
          ~s|"مرحبا بكم في المتجر"|,
          ~s|"この商品は在庫がありません"|,
          ~s|%{"en" => "Sold out", "es" => "Agotado"}|,
          ~s|[es: "Agotado", fr: "Epuise"]|,
          ~s|%{"fr" => %{"Shop" => "Boutique"}, "de" => %{"Shop" => "Laden"}}|
        ],
        do: assert(lines(parsed(bad), &foreign?/1) == [1], bad)

    for good <- [
          ~s|String.replace(text, "ة", "ه")|,
          ~s|%{"en" => :english, "es" => :spanish}|,
          ~s|["en", "es"]|,
          ~s|@doc "Reads مرحبا بكم as it is typed."|
        ],
        do: assert(lines(without_docs(parsed(good)), &foreign?/1) == [], good)

    assert foreign_file?("words.json", ~s|{"Shop": {"es": "Tienda", "fr": "Boutique"}}|)
    assert foreign_file?("default.po", "")
    refute foreign_file?("kit.json", ~s|{"template": "Shop"}|)
  end

  test "a window names the record it holds" do
    wrong =
      for file <- Path.wildcard("lib/**/*.heex"), name <- elsewhere(File.read!(file)) do
        "#{file}: @#{name}"
      end

    assert wrong == [],
           "The page can show another record by then. Give the title as a function of the record, " <>
             "`title={&gettext(\"Change {$name}\", name: &1.name)}` (`Shared.FormWindow`): #{said(wrong)}"
  end

  test "an amount is taken away as `a + -b` in an expression", %{code: code} do
    amounts = amounts()
    wrong = found(code, &takes_money_away(&1, amounts))

    assert wrong == [],
           "`a - b` of two amounts is nothing in memory, with no error (ash_money 0.2.8). Write `a + -b`: #{said(wrong)}"
  end

  test "an amount is of the type that checks it" do
    loose = for {resource, %{name: name}} <- fields(AshMoney.Types.Money), do: {resource, name}
    assert loose == [], "Make its type `MishkaCommerce.Amount`: #{inspect(loose)}"
  end

  test "an amount is rounded in one place", %{code: code} do
    agrees(found(code, &rounds/1), @rounds, "use `Amount.round/1`, which rounds half up")
  end

  test "two amounts are compared by their worth, never as structs", %{code: code} do
    names = amounts() -- @not_names
    all = names ++ answers(code)
    wrong = found(code, &compares_structs(&1, all)) ++ drawn(names)

    assert wrong == [],
           "Elixir compares the structs and says nothing: 9.00 is above 10.00 so. Use `Amount.compare/2`, `Amount.same?/2`, " <>
             "`Money.positive?/1`, `Enum.min_by(list, & &1.price, Amount)`, and `price[:amount]` in a query: #{said(wrong)}"
  end

  test "an amount is made by Amount alone, which reads no language", %{code: code} do
    makes = Map.new(code, fn {file, ast} -> {file, if(own_money?(ast), do: [], else: ast)} end)

    agrees(
      found(makes, &by_language/1),
      @makes,
      "use `Amount.of/2`, or `Amount.read/3` for what a person typed"
    )
  end

  test "a map of a resource has a shape" do
    loose =
      for resource <- Domain.resources(MishkaCommerce) -- @brought,
          %{name: name, type: type} <- Resource.attributes(resource),
          type in [Ash.Type.Map, {:array, Ash.Type.Map}],
          name not in shaped(resource),
          do: {resource, name}

    assert loose -- Map.keys(@maps) == [],
           "Give it a `sub_field` or a `dynamic_field` with a `validator:` in the resource's `guardedstruct`, or " <>
             "name it in @maps with its reason: #{inspect(loose -- Map.keys(@maps))}"

    assert Map.keys(@maps) -- loose == [], "Take off @maps what has a shape now"
  end

  test "nothing is said above a `defp`: the moduledoc or a better name says it" do
    left =
      for line <- File.stream!(@left),
          [count, file] <- [String.split(line)],
          into: %{},
          do: {file, String.to_integer(count)}

    now =
      for file <- Path.wildcard("{lib,test}/**/*.{ex,exs}"),
          count = file |> File.read!() |> above(),
          count > 0,
          into: %{},
          do: {file, count}

    more = for {file, count} <- now, count > Map.get(left, file, 0), do: file

    assert more == [],
           "Say it in the @moduledoc or with a better name, and take the comment away: #{said(more)}"

    fewer = for {file, count} <- left, count != now[file], do: "#{now[file] || 0} #{file}"
    assert fewer == [], "The list only gets shorter. Write in #{@left}: #{said(fewer)}"
  end

  test "the checks see what they are for" do
    template = """
      <button phx-click={FormWindow.open(@edit, record_id: @step.id)}>Change</button>
      <.live_component
        module={FormWindow}
        id={@edit}
        title={gettext("Change {$step}", step: @step.label)}
      />
    """

    assert elsewhere(template) == ["step"]
    assert elsewhere(String.replace(template, "step: @step", "step: &1")) == []

    comments = """
      # Why it is so,
      # and more.
      defp one, do: 1

      # TODO: the real one
      defp two, do: 2

      # About a public one
      def three, do: 3
    """

    assert above(comments) == 1

    code = ~S"""
    :telemetry.execute([:mishka_commerce, :stock, :held], %{}, %{})
    @event [:mishka_cms, :stock, :held]
    PluginRun.tell(event, payload, site_id)
    MishkaCommerce.PluginRun.ask(event, payload, site_id)
    defstruct [:text]
    import Ecto.Query
    Ash.read!(Product, authorize?: false)
    @right [:mishka_cms, :commerce_stock, :held]
    validate present([:name, :slug]), message: "is required"
    validate present([:line1, :city], at_least: 1)
    for field <- @needed, do: validate(present(field), message: "is required")
    validate present(@needed), message: "is required"
    defp sums(site_id), do: Order |> Ash.Query.set_tenant(site_id) |> Ash.Query.data_layer_query()
    defp ours(site_id), do: Order |> Ash.Query.filter(site_id == ^site_id) |> Ash.data_layer_query()
    socket |> start_async(:try, fn -> ask() end)
    socket |> Messages.start_async(:try, fn -> ask() end)
    """

    for {rule, lines} <- [
          {&event/1, [1, 2]},
          {&asks/1, [3, 4]},
          {&handmade/1, [5]},
          {&behind/1, [6, 7]},
          {&many_needed/1, [9, 12]},
          {&of_every_store/1, [13]},
          {&speechless/1, [15]}
        ],
        do: assert(lines(parsed(code), rule) == lines)

    money = ~S"""
    calculate :left, Amount, expr(total - paid)
    calculate :left, Amount, expr(total + -paid)
    calculate :late, :integer, expr(days - 1)
    change atomic_update(:credit, expr(credit - ^arg(:amount)))
    Ash.Query.filter(query, total + tax - paid > 0)
    calculate :left, Amount, expr(if(paid > 0, do: total - (paid + tax), else: total))
    calculate :left, :decimal, expr(total[:amount] - paid[:amount])
    def rest(total, paid), do: total - paid
    Money.round(total)
    """

    names = [:total, :paid, :credit, :amount, :tax]
    assert lines(parsed(money), &takes_money_away(&1, names)) == [1, 4, 5, 6]
    assert lines(parsed(money), &rounds/1) == [9]

    said = "defmodule Path do\n  @spec missing(map()) :: Money.t()\nend"

    compared = ~S"""
    if variant.price > other.price, do: 1
    price == nil
    max(price, least)
    Enum.min_by(variants, & &1.price)
    variants |> Enum.sort_by(& &1.price, :desc)
    Enum.sort_by(variants, & &1.price, {:desc, Amount})
    Enum.max(prices, Money)
    match?(%{price: ^seen}, variant)
    filter expr(price > ^least)
    filter expr(price[:amount] > ^least.amount)
    Money.compare(one, other)
    Amount.compare(variant.price, other.price) == :gt
    before.cost != now.cost
    Path.missing(order) > 0
    0 == Path.missing(order)
    order.cost != []
    Path.missing(order, true) > 0
    """

    assert lines(
             parsed(compared),
             &compares_structs(&1, [:price, :cost] ++ answers(%{"one" => parsed(said)}))
           ) ==
             [1, 3, 4, 5, 7, 8, 9, 11, 13, 14, 15]

    made = ~S"""
    Money.new(:USD, 12)
    Money.new(currency, "1.250")
    Money.new(currency, typed)
    Money.new!(currency, Decimal.new("1.25"))
    currency |> Money.new(typed)
    """

    assert lines(parsed(made), &by_language/1) == [2, 3, 5]
  end

  defp above(code) do
    code
    |> String.split("\n")
    |> Enum.chunk_by(&(&1 =~ ~r/^\s*#/))
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [[first | _lines], [next | _more]] ->
      first =~ ~r/^\s*#(?! TODO| credo:| sobelow_skip )/ and next =~ ~r/^\s*defp /
    end)
  end

  defp agrees(found, named, do_this) do
    files = Enum.uniq_by(found, &file/1)
    new = Enum.reject(files, &is_map_key(named, file(&1)))
    assert new == [], "Here #{do_this}, or name the file here with its reason: #{said(new)}"

    unused = Map.keys(named) -- Enum.map(files, &file/1)
    assert unused == [], "These exceptions are not needed any more: #{said(unused)}"
  end

  defp file(line), do: line |> String.split(":") |> hd()

  defp said(lines), do: Enum.join(lines, ", ")

  defp shaped(resource) do
    if Helpers.exports?(resource, :__guarded_field_name_set__, 0),
      do: MapSet.to_list(resource.__guarded_field_name_set__()),
      else: []
  end

  defp parsed(code), do: Code.string_to_quoted!(code)

  defp found(code, rule),
    do: for({file, ast} <- code, line <- lines(ast, rule), do: "#{file}:#{line}")

  defp lines(ast, rule) do
    {_ast, {lines, _last}} =
      ast
      |> Macro.prewalk({[], 1}, fn ast, {lines, last} ->
        line = line(ast) || last
        {ast, {if(rule.(ast), do: [line | lines], else: lines), line}}
      end)

    lines |> Enum.reverse() |> Enum.uniq()
  end

  defp line({_name, meta, _args}) when is_list(meta), do: meta[:line]
  defp line(_literal), do: nil

  defp without_docs(ast) do
    Macro.prewalk(ast, fn
      {:@, _, [{name, _, [_text]}]} when name in [:doc, :moduledoc, :typedoc] -> nil
      other -> other
    end)
  end

  defp foreign?(text) when is_binary(text), do: text =~ @foreign
  defp foreign?({:%{}, _, pairs}), do: by_language?(pairs)
  defp foreign?([_ | _] = pairs), do: by_language?(pairs)
  defp foreign?(_other), do: false

  defp by_language?(pairs) do
    texts =
      for {key, text} when is_binary(key) or is_atom(key) <- pairs,
          to_string(key) in @languages and worded?(text),
          uniq: true,
          do: key

    match?([_, _ | _], texts)
  end

  defp worded?(text) when is_binary(text), do: text != ""
  defp worded?({:%{}, _, pairs}), do: pairs != []
  defp worded?(%{} = map), do: map != %{}
  defp worded?(list), do: is_list(list) and list != []

  defp brought_files do
    for file <- Path.wildcard("priv/**/*"),
        not String.starts_with?(file, ["priv/repo/", "priv/resource_snapshots/"]),
        File.regular?(file),
        do: file
  end

  defp foreign_file?(file, text) do
    Path.extname(file) in [".po", ".pot"] or text =~ @foreign or
      (Path.extname(file) == ".json" and text |> Jason.decode!() |> by_language_inside?())
  end

  defp by_language_inside?(%{} = map) do
    map |> Map.to_list() |> by_language?() or
      Enum.any?(map, fn {_key, value} -> by_language_inside?(value) end)
  end

  defp by_language_inside?(list) when is_list(list), do: Enum.any?(list, &by_language_inside?/1)
  defp by_language_inside?(_text), do: false

  defp event([:mishka_commerce, second | _rest]) when is_atom(second), do: true

  defp event([:mishka_cms, second | _rest]) when is_atom(second),
    do: not String.starts_with?(to_string(second), "commerce_")

  defp event(_other), do: false

  defp asks({{:., _, [{:__aliases__, _, path}, name]}, _, [_event | _more]})
       when name in [:ask, :tell],
       do: List.last(path) == :PluginRun

  defp asks(_other), do: false

  defp handmade({:defstruct, _, [_fields]}), do: true
  defp handmade(_other), do: false

  defp behind({:__aliases__, _, [:Ecto, :Query | _rest]}), do: true
  defp behind({:authorize?, false}), do: true
  defp behind(_other), do: false

  defp elsewhere(template) do
    for [_all, window, name] <-
          Regex.scan(~r/FormWindow\.open\(@([\w.]+), record_id: @([\w.]+)\.id\)/, template),
        [part] <- Regex.scan(~r/<\.live_component\b(?:(?!<\.live_component).)*?\/>/s, template),
        part =~ "module={FormWindow}" and part =~ "id={@#{window}}",
        part =~ ~r/\b(title|sub)=\{(?:(?!\n    \w+=).)*@#{Regex.escape(name)}\b/s,
        uniq: true,
        do: name
  end

  defp many_needed({:present, _, [[_one, _two | _more]]}), do: true
  defp many_needed({:present, _, [{:@, _, _fields}]}), do: true
  defp many_needed(_other), do: false

  defp amounts,
    do: for({_resource, %{name: name}} <- fields(MishkaCommerce.Amount), uniq: true, do: name)

  defp answers(code) do
    for {_file, ast} <- code,
        {:defmodule, _, [{:__aliases__, _, module} | _body]} <- [first(ast)],
        {:"::", _, [{name, _, args}, {{:., _, [{:__aliases__, _, [:Money]}, :t]}, _, []}]} <-
          specs(ast),
        uniq: true,
        do: {List.last(module), name, length(args)}
  end

  defp first({:__block__, _, [first | _more]}), do: first
  defp first(ast), do: ast

  defp specs(ast) do
    {_ast, found} =
      Macro.prewalk(ast, [], fn
        {:@, _, [{:spec, _, [spec]}]} = node, found -> {node, [spec | found]}
        node, found -> {node, found}
      end)

    found
  end

  defp fields(type) do
    for resource <- Domain.resources(MishkaCommerce) -- @brought,
        field <-
          Resource.fields(resource) ++ Enum.flat_map(Resource.actions(resource), & &1.arguments),
        type in [field_type(resource, field), inside(field_type(resource, field))],
        uniq: true,
        do: {resource, field}
  end

  defp field_type(resource, %Ash.Resource.Aggregate{} = aggregate) do
    {:ok, type} = Resource.aggregate_type(resource, aggregate)
    type
  end

  defp field_type(_resource, field), do: Map.get(field, :type)

  defp inside({:array, type}), do: type
  defp inside(type), do: type

  defp takes_money_away({name, _, [_ | _] = args}, names) when name in [:expr, :filter],
    do: Enum.any?(args, fn arg -> within?(arg, &less?(&1, names)) end)

  defp takes_money_away({{:., _, [_module, :filter]}, _, [_ | _] = args}, names),
    do: Enum.any?(args, fn arg -> within?(arg, &less?(&1, names)) end)

  defp takes_money_away(_other, _names), do: false

  defp less?({:-, _, [left, right]}, names), do: money?(left, names) or money?(right, names)
  defp less?(_other, _names), do: false

  defp money?({:^, _, [{:arg, _, [name]}]}, names), do: name in names
  defp money?({name, _, context}, names) when is_atom(context), do: name in names

  defp money?({sign, _, [_ | _] = parts}, names) when sign in [:+, :-, :*, :type],
    do: Enum.any?(parts, &money?(&1, names))

  defp money?(_other, _names), do: false

  @compares [:<, :>, :<=, :>=, :==, :!=, :===, :!==]
  @whole [:min, :max, :min_max, :sort, :sort_by, :min_by, :max_by, :min_max_by]

  defp compares_structs({sign, _, [left, right]}, names) when sign in @compares,
    do:
      not no_amount?(left) and not no_amount?(right) and
        (amount?(left, names) or amount?(right, names))

  defp compares_structs({pick, _, [left, right]}, names) when pick in [:max, :min],
    do: amount?(left, names) or amount?(right, names)

  defp compares_structs({{:., _, [{:__aliases__, _, [:Enum]}, order]}, _, [_ | _] = args}, names)
       when order in @whole do
    match?({:__aliases__, _, [:Money]}, List.last(args)) or
      (Enum.any?(args, &of_amount?(&1, names)) and not Enum.any?(args, &by_worth?/1))
  end

  defp compares_structs({{:., _, [{:__aliases__, _, [:Money]}, :compare]}, _, _args}, _names),
    do: true

  defp compares_structs({name, {:^, _, [_seen]}}, names), do: name in names
  defp compares_structs(_other, _names), do: false

  defp no_amount?(literal), do: is_atom(literal) or is_list(literal)

  defp of_amount?({:&, _, [body]}, names), do: amount?(body, names)
  defp of_amount?(_other, _names), do: false

  defp by_worth?({:__aliases__, _, [:Amount]}), do: true
  defp by_worth?({way, {:__aliases__, _, [:Amount]}}) when way in [:asc, :desc], do: true
  defp by_worth?(_other), do: false

  defp amount?({:^, _, [inner]}, names), do: amount?(inner, names)
  defp amount?({:@, _, [inner]}, names), do: amount?(inner, names)
  defp amount?({{:., _, [Access, :get]}, _, [_row, name]}, names), do: name in names
  defp amount?({{:., _, [_row, name]}, _, []}, names), do: name in names

  defp amount?({{:., _, [{:__aliases__, _, module}, name]}, _, args}, names),
    do: {List.last(module), name, length(args)} in names

  defp amount?({name, _, context}, names) when is_atom(context), do: name in names
  defp amount?(_other, _names), do: false

  defp drawn(names) do
    pattern =
      ~r/[.@](#{Enum.join(names, "|")})\b(?! *(==|!=) *(nil|\[|:[a-z])) *(<|>|<=|>=|==|!=) /

    for file <- Path.wildcard("lib/**/*.{ex,heex}") ++ Path.wildcard("priv/kit_src/**/*.heex"),
        {text, line} <- file |> File.read!() |> String.split("\n") |> Enum.with_index(1),
        text =~ pattern,
        do: "#{file}:#{line}"
  end

  defp own_money?(ast), do: within?(ast, &alias_of_money?/1)

  defp alias_of_money?({:alias, _, [{:__aliases__, _, [:MishkaCommerce, :Money]}]}), do: true

  defp alias_of_money?({:alias, _, [{{:., _, [{:__aliases__, _, [_ | _]}, :{}]}, _, names}]}),
    do: Enum.any?(names, &match?({:__aliases__, _, [:Money]}, &1))

  defp alias_of_money?({:alias, _, [{:__aliases__, _, path}]}), do: List.last(path) == :Money
  defp alias_of_money?(_other), do: false

  defp by_language({{:., _, [{:__aliases__, _, [:Money]}, make]}, _, args})
       when make in [:new, :new!],
       do: args |> Enum.reject(&Keyword.keyword?/1) |> List.last() |> could_be_text?()

  defp by_language(_other), do: false

  defp could_be_text?(number) when is_integer(number), do: false
  defp could_be_text?({:-, _, [number]}) when is_integer(number), do: false
  defp could_be_text?({{:., _, [{:__aliases__, _, [:Decimal]}, _make]}, _, _args}), do: false
  defp could_be_text?(_other), do: true

  defp rounds({{:., _, [{:__aliases__, _, [:Money]}, :round]}, _, _args}), do: true
  defp rounds(_other), do: false

  defp speechless({:start_async, _, [_one, _two | _more]}), do: true
  defp speechless(_other), do: false

  defp of_every_store({kind, _, [_head, body]}) when kind in [:def, :defp],
    do: within?(body, &taken?/1) and not within?(body, &ours?/1)

  defp of_every_store(_other), do: false

  defp taken?({{:., _, [_module, :data_layer_query]}, _, _args}), do: true
  defp taken?(_other), do: false

  defp ours?({:==, _, [{:site_id, _, _context}, {:^, _, [_site_id]}]}), do: true
  defp ours?(_other), do: false

  defp within?(ast, rule), do: ast |> Macro.prewalker() |> Enum.any?(rule)
end
