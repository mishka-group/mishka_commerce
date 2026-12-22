# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.Meanwhile do
  @moduledoc """
  Two people have one record open and both save. The second save is refused
  (`MishkaCommerce.Resources.Fragments.EditedByPeople`), and this says so in the form, as its `on_error` hook:

    * what the other person changed and this one did not is taken in;
    * a field both changed keeps what was typed here, with the other's value under it;
    * a line by the Save button says what happened. Saving again keeps what is in the form.

  Nothing typed is lost and nothing is written until the second press. A save refused for another reason is
  left as gervaz words it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.StaleRecord
  alias MishkaCommerceWeb.FormTemplates.{Gates, Shown}
  alias MishkaGervaz.Form.Web.DataLoader.RecordLoader
  alias MishkaGervaz.Form.Web.State

  @doc "A form's `on_error` hook: the state to show after a refused save."
  @spec on_error(Phoenix.HTML.Form.t(), map()) :: map()
  def on_error(%{source: source}, state) do
    with true <- source |> AshPhoenix.Form.raw_errors() |> Enum.any?(&match?(%StaleRecord{}, &1)),
         {:ok, fresh} <- read_again(source, state) do
      over(source, fresh, state)
    else
      _another_error -> state
    end
  end

  defp read_again(%{data: %{id: id}, source: %{tenant: tenant}}, state) do
    RecordLoader.Default.load_for_edit(state, id, tenant: tenant, actor: state.current_user)
  end

  defp over(source, fresh, state) do
    now = fresh.source.data

    changes =
      for %{name: name} = field <- state.static.fields, Map.has_key?(now, name) do
        mine = Ash.Changeset.get_attribute(source.source, name)
        {field, who(Map.get(source.data, name), Map.get(now, name), mine)}
      end

    theirs = for {%{name: name}, :theirs} <- changes, do: name
    both = for {field, :both} <- changes, Gates.drawn?(field, state), do: field

    params =
      source |> AshPhoenix.Form.params() |> Map.drop(Enum.map(theirs, &to_string/1))

    State.update(state,
      form: AshPhoenix.Form.validate(fresh, params, errors: false),
      field_values: picks(state.field_values, theirs, now),
      errors: Map.new(both, &{&1.name, [their_value(&1, now, state)]}),
      form_errors: [
        gettext(
          "Somebody else saved this while you had it open. What you typed is kept and nothing is saved yet. Look it over, then save again."
        )
      ]
    )
  end

  defp who(before, before, _mine), do: :nobody
  defp who(before, _now, before), do: :theirs
  defp who(_before, now, now), do: :same
  defp who(_before, _now, _mine), do: :both

  defp picks(picked, theirs, now) do
    Map.new(picked, fn {name, value} ->
      {name, if(name in theirs, do: Map.get(now, name), else: value)}
    end)
  end

  defp their_value(field, now, state),
    do: field |> Shown.text(Map.get(now, field.name), state) |> said()

  @doc "The line under what both changed: the other's value as a text, nil when they emptied it, `:another` when it has no words."
  @spec said(String.t() | nil | :another) :: String.t()
  def said(nil), do: gettext("Somebody emptied this meanwhile. Save again to keep yours.")

  def said(:another), do: gettext("Somebody changed this meanwhile. Save again to keep yours.")

  def said(text) do
    gettext("Somebody changed this to “{$value}” meanwhile. Save again to keep yours.",
      value: text
    )
  end
end
