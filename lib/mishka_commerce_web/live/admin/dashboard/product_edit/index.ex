# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.ProductEdit.Index do
  @moduledoc """
  The product editor, `/admin/dashboard/commerce/products/new` and `/admin/dashboard/commerce/products/:id/edit` (#31).

  One page and one form make a product and change it, and one press saves the whole of it (ADR 0019): the texts of every
  language, the options and their variants, the photos, the parts of a set, the rules. Until that press the site sells what was
  saved last. Which part does what:

    * the form is `MishkaCommerce.Catalogue.Fragments.ProductForm`, and what it holds while a person types is
      `MishkaCommerceWeb.Parts.Catalogue.Editor.Draft`;
    * the cards around its fields are `MishkaCommerceWeb.Parts.Catalogue.Editor.Cards`;
    * this page knows the store, the language that is open, and what is not saved.

  ## Nothing typed is lost

  What is typed is kept for its person as they type (`MishkaCommerce.Catalogue.KeptEdit`). A page that was closed, or left by a
  link of the admin around it, offers it on the next visit; this page's own links ask first. When somebody else saves the
  product meanwhile, a page with nothing typed follows, and one with changes says so and takes theirs in on its save.

  An offer from an earlier visit that nobody answered stays: what is typed now is kept over it, a discard throws away this
  visit's typing alone, and bringing the offer back swaps the two. A refused save goes to what stopped it, and a save can be
  taken back while nobody changed the product since (`MishkaCommerceWeb.Parts.Catalogue.Editor.TakeBack`).
  A keep that fails is said once, and asks before the page is left; it never stops the page.

  ## Whose store

  A master on All stores edits a product in the store it is of, and picks a store before they make one. A product of another
  store is not here for a store's own admin, the same words as for one that never was.

  A key or a password that a plugin's kind asks for is never kept: the page says that it must be typed again.

  `?language=` opens it on a language, `?at=sold_out` at the rule for a variant that is sold out, and `?at=weight` at the
  first weight that is missing. The form comes after the page, so it says when it is drawn, and the page looks there then.

  Four places take a plugin's sections: `commerce:product_edit:sections`, `commerce:product_edit:set`,
  `commerce:product_edit:related` and `commerce:product_edit:sold_out`. The kinds of a product come from
  `MishkaCommerce.Plugin.ProductKind`.

  TODO: the custom fields come with their lane, and "Ask Automation" with the job that writes a product's words.

  The first units of a variant are counted here by who may count them, in a store that keeps them in one place.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.product_edit")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  alias MishkaCmsCore.Accounts.Checks.AccessPermissions
  alias MishkaCmsCore.Runtime.Languages
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCmsCoreWeb.Live.Admin.{Ask, LivePage, RecordPage}
  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.{Collections, Kinds, Product, ProductSheet}
  alias MishkaCommerce.Catalogue.Helpers.Stores
  alias MishkaCommerce.{Failure, Limits}
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerceWeb.{Components, UIAdapter}
  alias MishkaCommerceWeb.FieldTypes.{CustomFields, ProductDraft}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Cards, Draft, Held, TakeBack}
  alias MishkaCommerceWeb.Parts.Catalogue.ProductRow
  alias MishkaCommerceWeb.Parts.Offers.Words
  alias MishkaCommerceWeb.Shared.{LiveSwitch, Refusal, StoreName, StorePick}
  alias MishkaGervaz.Form.Web.Live, as: Form
  alias MishkaGervaz.Toast
  alias Phoenix.LiveView.JS

  @products "/admin/dashboard/commerce/products"
  @form "commerce-product-editor"
  @stock ["admin:dashboard:commerce:stock"]
  @keep_after 800

  @impl true
  def mount(_params, _session, socket) do
    new_socket =
      socket
      |> assign(
        products: @products,
        form: @form,
        product: nil,
        editor: nil,
        about: nil,
        defaults: %{},
        dirty?: false,
        typed: nil,
        timer: nil,
        unkept?: false,
        saved: nil,
        newer?: false,
        looks: 0,
        look_at: nil,
        opens_at: nil
      )
      |> Ask.attach()
      |> LiveSwitch.tables("products", &heard/1)
      |> Toast.attach()

    {:ok, new_socket}
  end

  @impl true
  def handle_params(%{"id" => id} = params, _uri, socket) do
    case ProductSheet.read(id, socket.assigns.current_user) do
      {:ok, product} ->
        new_socket =
          socket
          |> store(product.site_id)
          |> open(product, params["language"])
          |> at(params["at"])

        {:noreply, new_socket}

      :none ->
        {:noreply, assign(socket, product: nil, editor: nil, page_title: gettext("Product"))}
    end
  end

  def handle_params(params, _uri, %{assigns: %{current_user: %{site_id: nil}}} = socket),
    do: {:noreply, assign(socket, params: params, page_title: gettext("New product"))}

  def handle_params(params, _uri, %{assigns: %{current_user: %{site_id: site_id}}} = socket) do
    new_socket = socket |> store(site_id) |> open(nil, params["language"])
    {:noreply, new_socket}
  end

  defp at(socket, "sold_out"), do: assign(socket, :opens_at, "#{@form}-form_sold_out_way")

  defp at(%{assigns: %{product: %{variants: variants}}} = socket, "weight") do
    case Enum.find(variants, &(&1.active and is_nil(&1.weight_grams))) do
      nil ->
        socket

      %{id: id} ->
        cell = ProductDraft.cell_id("#{@form}-form_variants_grid", "#{id}.grams")
        assign(socket, :opens_at, cell)
    end
  end

  defp at(socket, _nowhere), do: socket

  defp store(%{assigns: %{current_user: user}} = socket, site_id) do
    editor = Keyword.fetch!(Reader.acting(user, site_id), :actor)
    facts = Map.get(Stores.facts([site_id]), site_id, %{currency: nil})
    [main | _more] = languages = Languages.site(site_id)

    about = %{
      site_id: site_id,
      store: StoreName.of(site_id),
      host: host(site_id),
      currency: facts.currency,
      languages: languages,
      language: main,
      kinds: Kinds.choices(site_id),
      types: Catalogue.types(editor),
      collections: Collections.names(site_id, :hand),
      automatic: [],
      first_stock?: first_stock?(site_id, editor),
      kept: nil,
      kept_version: nil,
      retype?: false,
      custom: Map.new([:product, :variant], &{&1, CustomFields.asked(&1, site_id)})
    }

    assign(socket, editor: editor, about: about, room?: Limits.allowed?(site_id, :product))
  end

  defp host(site_id) do
    case SiteState.get(site_id) do
      {:ok, %{host: host}} -> host
      {:error, :not_found} -> ""
    end
  end

  defp first_stock?(site_id, editor) do
    AccessPermissions.match?(editor, %{}, permissions: @stock) and
      site_id not in Stores.with_places([site_id])
  end

  defp open(%{assigns: %{about: about}} = socket, product, language) do
    kept = kept(product, socket.assigns)

    about = %{
      about
      | language: if(language in about.languages, do: language, else: about.language),
        automatic: automatic(product),
        kept: kept && kept.params,
        kept_version: kept && kept.version,
        retype?: false
    }

    socket
    |> assign(
      product: product,
      page_title: title(product),
      about: about,
      typed: nil,
      dirty?: false,
      newer?: false
    )
    |> defaults()
  end

  defp automatic(nil), do: []
  defp automatic(%{id: id, site_id: site_id}), do: Collections.automatic(id, site_id)

  defp title(nil), do: gettext("New product")
  defp title(product), do: gettext("Edit {$name}", name: ProductRow.name(product))

  defp kept(product, %{editor: editor, about: %{site_id: site_id}}),
    do: MishkaCommerce.kept_edit!(product && product.id, tenant: site_id, actor: editor)

  defp defaults(%{assigns: %{product: nil, about: about}} = socket),
    do: assign(socket, :defaults, %{about: about, draft: Draft.new(about.languages)})

  defp defaults(%{assigns: %{about: about}} = socket),
    do: assign(socket, :defaults, %{about: about})

  defp about(socket, changes),
    do: socket |> assign(:about, Map.merge(socket.assigns.about, changes)) |> defaults()

  ## What a press does

  @impl true
  def handle_event("language", %{"language" => language}, socket),
    do: {:noreply, language(socket, language)}

  def handle_event("look", %{"to" => to} = params, socket) when is_binary(to) do
    new_socket = socket |> language(params["language"]) |> look(to)
    {:noreply, new_socket}
  end

  def handle_event("discard", _params, %{assigns: %{product: product}} = socket) do
    body =
      if product,
        do: gettext("The editor goes back to the saved product."),
        else: gettext("The editor goes back to an empty product.")

    {:noreply, Ask.discard(socket, body, &discarded/1)}
  end

  def handle_event("kept_away", _params, socket) do
    {below, version} = Held.older(socket.assigns.about.kept)
    new_socket = socket |> about(%{kept: below, kept_version: version}) |> keep()
    {:noreply, new_socket}
  end

  def handle_event("leave", %{"to" => @products <> _page = to}, socket),
    do: {:noreply, leave(socket, to)}

  def handle_event("newer", _params, socket) do
    body =
      gettext("The page shows the product as somebody else saved it, without what you typed.")

    {:noreply, Ask.discard(socket, body, &discarded/1)}
  end

  def handle_event("delete", _params, %{assigns: %{product: %{} = product}} = socket) do
    name = ProductRow.name(product)

    question = [
      title: gettext("Delete {$name}?", name: name),
      body:
        gettext(
          "It leaves the site and every list for good. Orders that were placed keep its name and price. To delete it, type its name."
        ) <> Words.only_for(product),
      tone: :danger,
      answer: name,
      answer_label: gettext("Name of the product"),
      confirm_label: gettext("Delete for good")
    ]

    {:noreply, Ask.ask(socket, question, nil, &delete/1)}
  end

  def handle_event(_another, _params, socket), do: {:noreply, socket}

  defp language(%{assigns: %{about: %{languages: languages}}} = socket, language) do
    if language in languages, do: about(socket, %{language: language}), else: socket
  end

  defp look(socket, to), do: assign(socket, look_at: to, looks: socket.assigns.looks + 1)

  defp discarded(socket) do
    socket
    |> throw_away()
    |> again()
    |> Toast.push(:info, gettext("The changes are gone."))
  end

  defp again(
         %{assigns: %{product: product, current_user: user, about: %{language: language}}} =
           socket
       ) do
    fresh =
      case product && ProductSheet.read(product.id, user) do
        {:ok, now} -> open(socket, now, language)
        _new_or_gone -> open(socket, product, language)
      end

    send_update(Form,
      id: @form,
      reset: true,
      record_id: product && product.id,
      defaults: fresh.assigns.defaults
    )

    fresh
  end

  defp leave(%{assigns: %{dirty?: false}} = socket, to),
    do: push_navigate(socket, to: path(socket, to))

  defp leave(socket, to) do
    question = [
      title: gettext("Leave without saving?"),
      body:
        gettext(
          "What you typed is not saved. It is kept for you, and offered when you open this page again."
        ),
      tone: :warn,
      confirm_label: gettext("Leave"),
      cancel_label: gettext("Keep editing")
    ]

    Ask.ask(socket, question, nil, &left(&1, to))
  end

  defp delete(%{assigns: %{product: product, editor: editor}} = socket) do
    name = ProductRow.name(product)

    case MishkaCommerce.delete_product(product, tenant: product.site_id, actor: editor) do
      :ok ->
        socket
        |> put_flash(:info, gettext("{$name} is deleted.", name: name))
        |> push_navigate(to: path(socket, @products))

      {:error, error} ->
        Toast.push(socket, :error, Refusal.sentence(error))
    end
  end

  ## What the form says

  @impl true
  def handle_info({:form_dirty, @form, dirty?}, socket),
    do: {:noreply, assign(socket, :dirty?, dirty?)}

  def handle_info({:editor_typed, @form, fields}, socket) do
    new_socket = socket |> assign(:typed, fields) |> keep_soon()
    {:noreply, new_socket}
  end

  def handle_info(:editor_keep, socket) do
    new_socket = socket |> assign(:timer, nil) |> keep()
    {:noreply, new_socket}
  end

  def handle_info(:editor_brought_back, socket) do
    %{about: %{kept: kept}, typed: typed, product: product} = socket.assigns
    {below, version} = Held.older(kept)

    {offer, version} =
      if typed,
        do: {Held.over(typed, below, version), product && product.version},
        else: {below, version}

    changes = %{kept: offer, kept_version: version, retype?: Held.retype?(kept)}
    {:noreply, about(socket, changes)}
  end

  def handle_info({:editor_look, to}, socket), do: {:noreply, look(socket, to)}

  def handle_info({:editor_says, sentence}, socket),
    do: {:noreply, Toast.push(socket, :warn, sentence)}

  def handle_info({:editor_finished, outcome}, socket),
    do: {:noreply, assign(socket, :saved, outcome)}

  def handle_info({:toast_undo, {:product_save, _before, _saved} = undo}, socket) do
    new_socket =
      case TakeBack.run(undo, socket.assigns.current_user) do
        {:ok, _as_it_was} ->
          socket |> heard() |> Toast.push(:info, gettext("The save is taken back."))

        {:error, sentence} when is_binary(sentence) ->
          Toast.push(socket, :error, sentence)

        {:error, error} ->
          Toast.push(socket, :error, Refusal.sentence(error))
      end

    {:noreply, new_socket}
  end

  def handle_info({:form_saved, mode, %Product{} = product}, socket),
    do: {:noreply, saved(socket, mode, product)}

  def handle_info({:store_picked, site_id}, socket),
    do: {:noreply, StorePick.keep(socket, site_id, @products <> "/new")}

  def handle_info({:commerce, _area, _moment, _about} = message, socket),
    do: {:noreply, LivePage.heard_row(socket, message, %{}, &heard/1)}

  def handle_info(_not_ours, socket), do: {:noreply, socket}

  defp saved(%{assigns: %{about: %{language: language}}} = socket, mode, %{id: id}) do
    {:ok, now} = ProductSheet.read(id, socket.assigns.current_user)
    socket = socket |> throw_away() |> say(mode, now) |> assign(saved: nil)

    case mode do
      :create ->
        socket
        |> assign(product: now)
        |> again()
        |> push_patch(to: path(socket, "#{@products}/#{id}/edit?language=#{language}"))

      :update ->
        open(socket, now, language)
    end
  end

  defp say(%{assigns: %{saved: outcome, product: before}} = socket, mode, product) do
    outcome = outcome || %{stock: :not_asked, live: :not_asked}

    undo = TakeBack.offer(before, product)
    page = path(socket, "#{@products}/#{product.id}")
    link = [navigate: page, link_label: gettext("Open the product")]
    ways = if undo, do: [undo: undo] ++ link, else: link

    socket
    |> Toast.push(:ok, done(mode, product.status, ProductRow.name(product)), ways)
    |> refused(outcome.stock, &gettext("Its stock is not counted yet: {$why}", why: &1))
    |> refused(outcome.live, &gettext("It is not live yet: {$why}", why: &1))
  end

  defp refused(socket, {:refused, error}, words),
    do: Toast.push(socket, :warn, words.(Refusal.sentence(error)))

  defp refused(socket, _done, _words), do: socket

  defp done(:create, :live, name), do: gettext("{$name} is created and live.", name: name)
  defp done(:create, _status, name), do: gettext("{$name} is created as a draft.", name: name)

  defp done(:update, :live, name),
    do: gettext("{$name} is saved. The site shows the new version.", name: name)

  defp done(:update, _status, name), do: gettext("{$name} is saved.", name: name)

  defp heard(%{assigns: %{product: %{id: id, version: version}, current_user: user}} = socket) do
    case ProductSheet.read(id, user) do
      {:ok, %{version: ^version}} -> socket
      {:ok, _newer} -> newer(socket)
      :none -> assign(socket, product: nil, editor: nil)
    end
  end

  defp heard(socket), do: socket

  defp newer(%{assigns: %{dirty?: true}} = socket), do: assign(socket, :newer?, true)
  defp newer(socket), do: again(socket)

  ## What is kept

  defp keep_soon(%{assigns: %{timer: nil}} = socket),
    do: assign(socket, :timer, Process.send_after(self(), :editor_keep, @keep_after))

  defp keep_soon(socket), do: socket

  defp keep(%{assigns: %{editor: nil}} = socket), do: socket
  defp keep(%{assigns: %{typed: nil}} = socket), do: throw_away(socket)

  defp keep(%{assigns: %{typed: fields, product: product, editor: editor, about: about}} = socket) do
    kept =
      MishkaCommerce.keep_edit(
        %{
          product_id: product && product.id,
          params: params(fields, about),
          version: product && product.version
        },
        tenant: about.site_id,
        actor: editor
      )

    case kept do
      {:ok, _kept} -> assign(socket, :unkept?, false)
      {:error, error} -> unkept(socket, error)
    end
  end

  defp params(fields, %{retype?: retype?, kept: kept, kept_version: version}) do
    fields = if retype?, do: Held.retype(fields), else: fields
    Held.over(fields, kept, version)
  end

  defp unkept(%{assigns: %{unkept?: told?}} = socket, error) do
    Failure.log("keeping what was typed in the product editor", :error, error, [])

    words =
      gettext("What you type here is not kept right now. Save it, or copy it, before you leave.")

    if told?,
      do: socket,
      else: socket |> assign(:unkept?, true) |> Toast.push(:warn, words)
  end

  defp left(socket, to) do
    case socket |> assign(:unkept?, false) |> keep() do
      %{assigns: %{unkept?: true, editor: %{}}} = staying -> staying
      kept -> push_navigate(kept, to: path(kept, to))
    end
  end

  defp throw_away(%{assigns: %{editor: nil}} = socket), do: assign(socket, :typed, nil)

  defp throw_away(%{assigns: %{about: %{kept: %{} = offer} = about} = assigns} = socket) do
    written =
      MishkaCommerce.keep_edit(
        %{
          product_id: assigns.product && assigns.product.id,
          params: offer,
          version: about.kept_version
        },
        tenant: about.site_id,
        actor: assigns.editor
      )

    with {:error, error} <- written,
         do: Failure.log("keeping an older offer of the product editor", :error, error, [])

    assign(socket, typed: nil, unkept?: false)
  end

  defp throw_away(
         %{assigns: %{product: product, editor: editor, about: %{site_id: site_id}}} = socket
       ) do
    opts = [tenant: site_id, actor: editor]

    with {:ok, %{} = kept} <- MishkaCommerce.kept_edit(product && product.id, opts),
         :ok <- MishkaCommerce.throw_edit_away(kept, opts) do
      :ok
    else
      {:ok, nil} ->
        :ok

      {:error, error} ->
        Failure.log("throwing away what was kept of the product editor", :error, error, [])
    end

    assign(socket, typed: nil, unkept?: false)
  end

  ## Drawing

  defp crumbs(socket, assigns) do
    home = path(socket, "/admin/dashboard/commerce")

    [
      %{label: gettext("Commerce"), navigate: home},
      way(gettext("Products"), @products, socket, assigns),
      %{
        label:
          if(assigns.product, do: ProductRow.name(assigns.product), else: gettext("New product"))
      }
    ]
  end

  defp way(label, to, _socket, %{dirty?: true}),
    do: %{label: label, press: JS.push("leave", value: %{to: to})}

  defp way(label, to, socket, _clean), do: %{label: label, navigate: path(socket, to)}

  defp held(nil), do: 0
  defp held(%{variants: variants}), do: Enum.sum_by(variants, &(&1.listed.held || 0))
end
