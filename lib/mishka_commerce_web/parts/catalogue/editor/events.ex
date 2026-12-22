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
  | `photo_add` | a picture of the media library, by its `url` |
  | `remove`, `move` | a row of the photos, the parts or the products beside it |
  | `fill`, `language_state`, `follow_name` | a language |
  | `bring_back` | what was typed before and not saved |

  A press that takes saved variants away opens the form's own question first, and nothing changes until it is answered. One
  that is refused tells the page `{:editor_says, sentence}`.

  A pick of the two search boxes, `add_part` and `add_related`, becomes a row and leaves the box empty.
  """

  use MishkaGervaz.Form.Web.Events
  use Gettext, backend: MishkaCmsCore.Gettext

  import Phoenix.Component, only: [assign: 3]

  require Ash.Query

  alias MishkaCmsCore.Runtime.Media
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
        draft = {:whole, state |> Draft.held() |> Draft.again(kept)}
        given = fields |> Map.delete("retype") |> Map.put("draft", draft)

        # The fields of a kind are read by the kind that is picked, so it comes first.
        %{assigns: %{form_state: of_kind}} =
          picked =
          Validation.validate(state, %{"form" => Map.take(given, ["kind"])}, socket, nil, nil)

        {:noreply, Validation.validate(of_kind, %{"form" => given}, picked, nil, nil)}

      _nothing_kept ->
        {:noreply, socket}
    end
  end

  def handle("editor", %{"op" => op} = params, %{assigns: %{form_state: state}} = socket) do
    answered = op |> step(params, Draft.held(state), state) |> answer(socket)
    stay_on(op, params, state)
    {:noreply, answered}
  end

  def handle(
        "question_confirm",
        _params,
        %{assigns: %{question: %{event: @lost, params: %{"draft" => draft}}}} = socket
      ),
      do: {:noreply, socket |> assign(:question, nil) |> put(draft)}

  def handle(event, params, socket), do: super(event, params, socket)

  # A row that moved keeps the focus on the button that moved it.
  defp stay_on("move", %{"list" => list, "key" => key, "way" => way}, %{static: %{id: id}})
       when is_map_key(@boxes, list),
       do: send(self(), {:editor_look, "#{id}-form_#{@boxes[list]}-#{key}-#{way}"})

  defp stay_on(_op, _params, _state), do: :ok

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

  defp step("photo_add", %{"url" => url}, draft, state) when is_binary(url) do
    case picture(url, Held.about(state).site_id) do
      %{} = media -> Draft.add_photo(draft, media)
      nil -> {:refuse, gettext("That picture is not in this site's library.")}
    end
  end

  defp step(_unknown, _params, draft, _state), do: {:ok, draft}

  defp picture(url, site_id) do
    path = "/" <> String.trim_leading(url, "/")
    paths = [path, String.trim_leading(path, "/")]

    Media
    |> Ash.Query.for_read(:read, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(relative_path in ^paths and type == :images)
    |> Ash.Query.limit(1)
    |> Ash.read_one!(page: false)
  end
end
