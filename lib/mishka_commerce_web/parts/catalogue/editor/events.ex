# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Catalogue.Editor.Events do
  @moduledoc """
  The presses of the product editor that change its rows: an option, a value, a photo, a part. Each is the form's event
  `"editor"` with an `op`, answered by a function of `MishkaCommerceWeb.Parts.Catalogue.Editor.Draft`.

  | `op` | What |
  |---|---|
  | `option_add`, `option_remove`, `value_add`, `value_remove`, `apply` | the options and their variants |
  | `value_rename`, `value_picture`, `value_bare` | what a value of an option is called, its picture, by its `url`, and taking that away |
  | `variant_file` | a file of the library in a custom field of a variant, by its `url` |
  | `photo_add` | a picture of the media library, by its `url` |
  | `remove`, `move` | a row of the photos, the parts or the products beside it |
  | `fill`, `language_state`, `follow_name` | a language |
  | `bring_back` | what was typed before and not saved |

  A press that takes saved variants away opens the form's own question first, and nothing changes until it is answered. One
  that is refused tells the page `{:editor_says, sentence}`.

  A pick of the two search boxes, `add_part` and `add_related`, becomes a row and leaves the box empty.

  A row that moved keeps the focus on the button that moved it. A new option takes the focus to its name, and one that is
  taken away leaves it on the option before it, or on "Add an option" when there is none.
  """

  use MishkaGervaz.Form.Web.Events
  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.Component, only: [assign: 3]

  alias MishkaCommerce.Catalogue
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerceWeb.Parts.Catalogue.Editor.{Draft, Held, Validation}
  alias MishkaGervaz.Question

  @lost "editor_lost"
  @boxes %{"photos" => "photos_box", "parts" => "parts_box", "related" => "related_box"}

  @impl true
  def handle(_event, _params, %{assigns: %{form_state: %{form: nil}}} = socket) do
    {:noreply, socket}
  end

  def handle("typing", _half_a_value, socket), do: {:noreply, socket}

  def handle("editor", %{"op" => "bring_back"}, %{assigns: %{form_state: state}} = socket) do
    case Held.about(state) do
      %{kept: %{"draft" => %{} = kept} = fields} ->
        send(self(), :editor_brought_back)
        draft = state |> Draft.held() |> Draft.again(kept)
        given = fields |> Held.of_form() |> Map.put("draft", {:whole, draft})

        # The fields of a kind are read by the kind that is picked, so it comes first.
        %{assigns: %{form_state: of_kind}} =
          picked =
          Validation.validate(state, %{"form" => Map.take(given, ["kind"])}, socket)

        {:noreply, Validation.validate(of_kind, %{"form" => given}, picked, nil, nil)}

      _nothing_kept ->
        {:noreply, socket}
    end
  end

  def handle("editor", %{"op" => op} = params, %{assigns: %{form_state: state}} = socket) do
    answered = op |> step(params, Draft.held(state), state) |> answer(socket)
    stay_on(op, params, state)
    follow_options(state, answered)
    {:noreply, answered}
  end

  def handle(
        "question_confirm",
        _params,
        %{assigns: %{question: %{event: @lost, params: %{"draft" => draft}}}} = socket
      ) do
    answered = socket |> assign(:question, nil) |> put(draft)
    follow_options(socket.assigns.form_state, answered)
    {:noreply, answered}
  end

  def handle(event, params, socket), do: super(event, params, socket)

  defp stay_on("move", %{"list" => list, "key" => key, "way" => way}, %{static: %{id: id}})
       when is_map_key(@boxes, list),
       do: send(self(), {:editor_look, "#{id}-form_#{@boxes[list]}-#{key}-#{way}"})

  defp stay_on(_op, _params, _state), do: :ok

  defp follow_options(%{static: %{id: id}} = before, %{assigns: %{form_state: now}}) do
    had = option_keys(before)
    has = option_keys(now)

    case {has -- had, had -- has} do
      {[key | _more], _gone} ->
        send(self(), {:editor_look, "#{id}-form_variants_grid-#{key}"})

      {[], [gone | _more]} ->
        send(self(), {:editor_look, beside(had, has, gone, id)})

      {[], []} ->
        :ok
    end
  end

  defp option_keys(state), do: Enum.map(Draft.held(state)["options"], & &1["key"])

  defp beside(_had, [], _gone, _id), do: "commerce-editor-option-add"

  defp beside(had, has, gone, id) do
    at = max(Enum.find_index(had, &(&1 == gone)) - 1, 0)
    "#{id}-form_variants_grid-#{Enum.at(has, at)}"
  end

  @doc "Puts what a step made of the draft on the form: the draft, why it was refused, or the question before it."
  @spec answer(Draft.step(), Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def answer({:ok, draft}, socket), do: put(socket, draft)

  def answer({:refuse, sentence}, socket) do
    send(self(), {:editor_says, sentence})
    socket
  end

  def answer({:ask, lost, draft}, %{assigns: %{form_state: state}} = socket) do
    question = lost |> question(Draft.held(state)) |> Question.build(nil)
    assign(socket, :question, Question.pending(question, @lost, %{"draft" => draft}))
  end

  defp put(%{assigns: %{form_state: state}} = socket, draft),
    do: Validation.validate(state, %{"form" => %{"draft" => {:whole, draft}}}, socket, nil, nil)

  defp question(lost, draft) do
    names = lost |> Enum.take(4) |> Enum.map(&Draft.label(&1, draft)) |> Bidi.listed()
    more = length(lost) - 4

    [
      title:
        gettext(
          ".input {$count :number}\n.match $count\none {{Take {$count} variant away?}}\n* {{Take {$count} variants away?}}",
          count: length(lost)
        ),
      body: gone(names, more),
      tone: :warn,
      confirm_label: gettext("Take away")
    ]
  end

  defp gone(names, more) when more > 0 do
    gettext(
      "{$names} and {$more} more go with their prices, codes and stock numbers once you save. Orders keep their lines.",
      names: names,
      more: more
    )
  end

  defp gone(names, _more) do
    gettext(
      "{$names}: the price, the code and the stock number go once you save. Orders keep their lines.",
      names: names
    )
  end

  ## What a press does

  defp step("option_add", _params, draft, _state), do: Draft.add_option(draft)
  defp step("option_remove", %{"key" => key}, draft, _state), do: Draft.remove_option(draft, key)

  defp step("value_add", %{"key" => key, "value" => text}, draft, _state),
    do: Draft.add_values(draft, key, text)

  defp step("value_remove", %{"key" => key, "name" => value}, draft, _state),
    do: Draft.remove_value(draft, key, value)

  defp step("value_rename", %{"option" => key, "name" => value, "value" => typed}, draft, _state),
    do: Draft.rename_value(draft, key, value, typed)

  defp step("value_picture", %{"key" => key, "name" => value, "url" => url}, draft, state)
       when is_binary(url),
       do: of_library(url, state, &Draft.value_picture(draft, key, value, &1))

  defp step("value_bare", %{"key" => key, "name" => value}, draft, _state),
    do: Draft.value_picture(draft, key, value, nil)

  defp step("apply", params, draft, _state), do: Draft.apply_to_all(draft, params)

  defp step("remove", %{"list" => list, "key" => key}, draft, _state)
       when list in ["photos", "parts", "related"],
       do: Draft.remove(draft, list, key)

  defp step("move", %{"list" => list, "key" => key, "way" => way}, draft, _state)
       when list in ["photos", "parts", "related"],
       do: Draft.move(draft, list, key, way)

  defp step("fill", %{"language" => language}, draft, state),
    do: Draft.fill(draft, language, hd(Held.about(state).languages))

  defp step("language_state", %{"language" => language, "to" => to}, draft, _state),
    do: Draft.language_state(draft, language, to)

  defp step("follow_name", %{"language" => language}, draft, _state),
    do: Draft.follow_name(draft, language)

  defp step("photo_add", %{"url" => url}, draft, state) when is_binary(url),
    do: of_library(url, state, &Draft.add_photo(draft, &1))

  defp step("variant_file", %{"key" => key, "field" => field, "url" => "" <> url}, draft, _state)
       when is_binary(key) and is_binary(field),
       do: Draft.variant_file(draft, key, field, url)

  defp step(_unknown, _params, draft, _state), do: {:ok, draft}

  defp of_library(url, state, take) do
    case Catalogue.picture(url, Held.about(state).site_id) do
      %{} = media -> take.(media)
      nil -> {:refuse, gettext("That picture is not in this site's library.")}
    end
  end
end
