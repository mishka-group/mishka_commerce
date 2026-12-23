# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Submit do
  @moduledoc """
  The one save of the product editor (ADR 0019): the product's own fields, its texts, options, variants, photos, parts and
  the products beside it in one action, or nothing of it.

    * A draft with a mistake, or a search with a text nobody picked, never reaches the action: each is said at its box.
    * Off the site, back to a draft or away is part of the save (`goes_to`). Going live, and the first stock of new
      variants, follow it (`MishkaCommerce.Catalogue.finish/3`), so what was typed is saved whatever they answer. The page
      is told as `{:editor_finished, outcome}` before gervaz's `{:form_saved, mode, product}`.
    * What the action refused is put at its cell. When somebody else saved in between, what only they changed is taken in
      and the rest stays as it was typed here, with theirs said under each cell both changed (`MishkaCommerceWeb.FormTemplates.Meanwhile`).
    * Where the product goes and whether it is taxed are read from the record, so gervaz takes neither in by itself
      after such a save: this does.
  """

  use MishkaGervaz.Form.Web.Events.SubmitHandler

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Catalogue.Collections
  alias MishkaCommerceWeb.FormTemplates.{Meanwhile, TypedPick}
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Check, Draft, Held, Validation, Words}
  alias MishkaGervaz.Form.Web.Events.SubmitHandler
  alias Phoenix.Component

  def submit(state, params, socket) do
    %{assigns: %{form_state: checked}} =
      validated = Validation.validate(state, params, socket, nil, nil)

    %{assigns: %{form_state: typed}} = socket = TypedPick.settle(checked, validated)
    draft = Draft.held(typed)
    untaken = typed |> TypedPick.untaken() |> Map.keys()
    left = Map.take(typed.errors, untaken)

    case Map.merge(left, Check.mistakes(draft, Held.about(typed), :save)) do
      wrong when wrong == %{} ->
        posted = params |> Map.get("form", params) |> Map.put("draft", draft)
        super(typed, %{"form" => posted}, socket)

      wrong ->
        errors = Map.merge(typed.errors, wrong)
        refused = State.update(typed, errors: errors, failed_saves: typed.failed_saves + 1)
        look_at_problems()
        Component.assign(socket, :form_state, refused)
    end
  end

  def transform_params(state, params) do
    about = Held.about(state)
    draft = params["draft"]

    state
    |> super(params)
    |> Map.merge(%{
      "draft" => draft,
      "content" => Check.content(draft, about),
      "goes_to" => goes_to(params["status_to"], Held.product(state)),
      "tax_kind" => tax_kind(params["taxed"], Held.product(state))
    })
    |> in_collections(params, state)
    |> without_kind(state)
  end

  defp in_collections(posted, params, state) do
    product = Held.product(state)
    before = Words.in_collections(product)
    mine = ticked(params["collection_ids"])

    if Words.collections?(state) and Enum.sort(mine) != Enum.sort(before),
      do: Map.put(posted, "collection_ids", Words.together(mine, before, in_now(product))),
      else: Map.delete(posted, "collection_ids")
  end

  defp in_now(%{id: id, site_id: site_id}),
    do: Words.in_collections(%{collections: Collections.of_products([id], site_id)[id]})

  defp in_now(nil), do: []

  defp ticked(ids) when is_list(ids), do: Enum.reject(ids, &(&1 == ""))
  defp ticked(_none), do: []

  defp goes_to("live", %{status: :archived}), do: "draft"
  defp goes_to(to, %{status: status}), do: if(to != to_string(status), do: off_the_site(to))
  defp goes_to(to, nil), do: off_the_site(to)

  defp off_the_site(to) when to in ["draft", "hidden", "archived"], do: to
  defp off_the_site(_live), do: nil

  defp tax_kind(taxed, _product) when taxed in ["false", false], do: "none"
  defp tax_kind(_taxed, %{tax_kind: kind}) when kind != "none", do: kind
  defp tax_kind(_taxed, _product), do: "standard"

  defp without_kind(params, state) do
    if Held.kind_asks?(state), do: params, else: Map.put(params, "kind_data", %{})
  end

  def after_save(state, product, socket) do
    outcome = finish(state, product)
    send(self(), {:editor_finished, Map.take(outcome, [:stock, :live])})
    super(state, outcome.product, socket)
  end

  defp finish(state, %{site_id: site_id, status: status} = product) do
    counts? = Held.about(state).first_stock? and Held.counted?(state) and not Held.set?(state)
    stock = if counts?, do: state |> Draft.held() |> Check.stock(), else: %{}
    live? = Held.text(state, :status_to) == "live" and status != :live

    Catalogue.finish(product, %{stock: stock, live?: live?},
      tenant: site_id,
      actor: state.current_user
    )
  end

  @doc "The form's `on_error` hook: each refusal at its cell, and what somebody else saved in between taken in."
  @spec on_error(Phoenix.HTML.Form.t(), map()) :: map()
  def on_error(%{source: source} = form, state) do
    look_at_problems()

    case Meanwhile.on_error(form, state) do
      ^state -> placed(source, state)
      fresh -> taken_in(source, fresh)
    end
  end

  defp look_at_problems, do: send(self(), {:editor_look, "commerce-editor-problems"})

  defp placed(source, state) do
    {of_parts, others} = Enum.split_with(source.source.errors, &Check.of_parts?/1)
    refused = Check.refused(of_parts, Draft.held(state), Held.about(state))

    {of_fields, of_form} =
      %{source | source: %{source.source | errors: others}}
      |> SubmitHandler.save_errors(SubmitHandler.error_fields(state))

    of_form = if others == [], do: [], else: Enum.map(of_form, &plan/1)
    State.update(state, errors: Map.merge(of_fields, refused), form_errors: of_form)
  end

  defp plan(sentence) do
    room = dgettext("errors", "the store's plan has no room for more")

    if String.ends_with?(sentence, room),
      do:
        gettext(
          "The store's plan has no room for one more product. Nothing you typed is lost: archive a product, then save again."
        ),
      else: sentence
  end

  defp taken_in(%{data: before}, %{form: %{source: fresh} = form} = state) do
    languages = Held.about(state).languages
    mine = Draft.held(state)

    theirs = Draft.from(fresh.data, languages)
    {draft, clashes} = before |> Draft.from(languages) |> Draft.meanwhile(mine, theirs)

    params = fresh.params |> Map.put("draft", draft) |> theirs(before, fresh.data)
    source = %{fresh | params: params}
    errors = Map.merge(state.errors, Check.meanwhile(clashes))
    State.update(state, form: %{form | source: source, params: source.params}, errors: errors)
  end

  defp theirs(params, before, now) do
    params
    |> follow("status_to", to_string(before.status), to_string(now.status))
    |> follow("taxed", to_string(before.tax_kind != "none"), to_string(now.tax_kind != "none"))
    |> follow_collections(Words.in_collections(before), Words.in_collections(now))
  end

  defp follow_collections(%{"collection_ids" => ids} = params, before, now),
    do: Map.put(params, "collection_ids", ids |> ticked() |> Words.together(before, now))

  defp follow_collections(params, _before, _now), do: params

  defp follow(params, name, before, now),
    do: if(to_string(params[name]) == before, do: Map.put(params, name, now), else: params)
end
