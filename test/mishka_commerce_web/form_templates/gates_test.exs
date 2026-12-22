# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FormTemplates.GatesTest do
  @moduledoc """
  What each person sees of a form with one of each gate (`MishkaCommerce.Samples.Gated`): the same in every
  form template of Commerce and in the Review step as in gervaz's Standard one.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias MishkaCommerce.Samples.Gated
  alias MishkaCommerceWeb.FieldTypes.Review
  alias MishkaCommerceWeb.FormTemplates.{Cards, Confirm, Read, Split}
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Form.Templates.Standard
  alias MishkaGervaz.Form.Web.DataLoader.RecordLoader
  alias MishkaGervaz.Form.Web.State

  @people %{
    master: %{site_id: nil, role: :master},
    admin: %{site_id: "a-store", role: :admin},
    staff: %{site_id: "a-store", role: :staff}
  }

  @everyone ~w(open readonly child loose)
  @sees %{
    master: @everyone ++ ~w(masters_group masters_field by_role forbidden loose_masters),
    admin: @everyone ++ ~w(by_role),
    staff: @everyone
  }

  setup_all do
    values = Map.new(Gated.texts(), &{&1, mark(&1)})
    record = Gated |> Ash.Changeset.for_create(:create, values) |> Ash.create!(authorize?: false)
    %{record: record}
  end

  for {person, _user} <- @people, look <- [Cards, Split, Confirm, Read, :review] do
    test "#{person} sees in #{inspect(look)} what Standard shows, and nothing a policy forbids",
         %{
           record: record
         } do
      person = unquote(person)
      html = drawn(unquote(look), state(record, @people[person]))

      assert seen(html) == Enum.sort(@sees[person])
      refute html =~ "ForbiddenField"
    end
  end

  test "the list above is what gervaz's own template shows, but for the field it has no rule for",
       %{
         record: record
       } do
    for {person, user} <- @people do
      state = state(record, user)
      shut = Map.put(state.form.data, :forbidden, nil)
      form = %{state.form | data: shut}

      form = %{
        form
        | source: %{form.source | data: shut, source: %{form.source.source | data: shut}}
      }

      assert (drawn(Standard, %{state | form: form}) |> seen()) -- ["forbidden"] ==
               Enum.sort(@sees[person]) -- ["forbidden"]
    end
  end

  defp mark(name), do: "<#{name}>" |> String.replace(["<", ">"], "|")

  defp seen(html) do
    ~r/\|(\w+)\|/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp state(record, user) do
    state = State.Default.init("gated", Gated, user)

    {:ok, form} =
      RecordLoader.Default.load_for_edit(State.update(state, mode: :update), record.id)

    State.update(state,
      mode: :update,
      loading: :loaded,
      form: form,
      field_values: %{open: mark(:open)}
    )
  end

  # The Review step reads the steps before its own: here one step of every group, then its own.
  defp drawn(:review, state) do
    names = Enum.map(state.static.groups, & &1.name) ++ [:loose]
    loose = Enum.filter(state.static.fields, &(&1.name in [:loose, :loose_masters]))
    group = %{name: :loose, fields: [:loose, :loose_masters], resolved_fields: loose}
    step = %{name: :all, groups: names, ui: %{label: "All"}}

    static = %{state.static | groups: state.static.groups ++ [group], steps: [step]}

    %{
      __changed__: nil,
      id: "review",
      static: static,
      state: %{state | static: static},
      myself: nil
    }
    |> Review.render(%{name: :review})
    |> rendered_to_string()
  end

  defp drawn(template, state) do
    %{
      __changed__: nil,
      static: %{state.static | ui_adapter: UIAdapter},
      state: state,
      myself: nil,
      uploads: %{}
    }
    |> template.render()
    |> rendered_to_string()
  end
end
