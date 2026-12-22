# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.IoRequest do
  @moduledoc """
  What a person asks for when they take rows out of a list or bring rows in: which rows, the format, the
  columns, or where the file is and what to do with rows that exist. It is never saved. The page is sent
  `{:form_saved, :create, %IoRequest{}}` and starts the run from it.

  An import is a try unless the person turns "Try it first" off. The form that asks is
  `MishkaCommerceWeb.Shared.IoForm`.
  """

  use Ash.Resource, domain: MishkaCommerce, extensions: [MishkaGervaz.Resource]
  use MishkaGervaz.Messages, backend: MishkaCmsCore.Gettext

  @export &MishkaCommerce.Store.IoRequest.export?/1
  @import &MishkaCommerce.Store.IoRequest.import?/1

  mishka_gervaz do
    form do
      identity do
        name :io_request
      end

      source do
        actions do
          create :ask
          read :read
        end

        access :update, false
      end

      fields do
        field :task, :choice_cards do
          options [
            [
              label: dgettext_noop("mishka_gervaz", "Export"),
              value: "export",
              description: dgettext_noop("mishka_gervaz", "Take rows out as a file")
            ],
            [
              label: dgettext_noop("mishka_gervaz", "Import"),
              value: "import",
              description: dgettext_noop("mishka_gervaz", "Bring rows in from a file")
            ]
          ]

          visible fn state -> state.defaults[:only] != :export end

          ui do
            label fn -> dgettext("mishka_gervaz", "What to do") end
            class "grid grid-cols-1 gap-[9px] sm:grid-cols-2"
            span 2
          end
        end

        field :rows, :select do
          required true
          options fn state -> state.defaults[:row_choices] || [] end
          visible @export

          ui do
            label fn -> dgettext("mishka_gervaz", "Which rows") end
          end
        end

        field :format, :select do
          required true
          options fn state -> state.defaults[:format_choices] || [] end
          visible @export

          ui do
            label fn -> dgettext("mishka_gervaz", "Format") end

            description fn ->
              dgettext("mishka_gervaz", "A plugin can add a format or a place to send it to.")
            end
          end
        end

        field :columns, :multi_select do
          options fn state -> state.defaults[:column_choices] || [] end
          visible @export

          ui do
            label fn -> dgettext("mishka_gervaz", "Columns") end
            span 2
          end
        end

        field :keep_ids, :toggle do
          visible @export

          ui do
            label fn -> dgettext("mishka_gervaz", "Keep the ids in the file") end

            description fn ->
              dgettext("mishka_gervaz", "With them an import finds the same rows again.")
            end

            span 2
          end
        end

        field :link, :text do
          visible @import

          ui do
            label fn -> dgettext("mishka_gervaz", "Link to the file") end
            placeholder "https://example.com/rows.csv"

            description fn ->
              dgettext(
                "mishka_gervaz",
                "A CSV, Excel or JSON file anyone with the link can open."
              )
            end

            span 2
          end
        end

        field :existing, :select do
          required true

          options [
            {dgettext_noop("mishka_gervaz", "Update them, and add the new ones"), "both"},
            {dgettext_noop("mishka_gervaz", "Leave them, only add new ones"), "add"},
            {dgettext_noop("mishka_gervaz", "Update them, add nothing"), "update"}
          ]

          visible @import

          ui do
            label fn -> dgettext("mishka_gervaz", "Rows that already exist") end
          end
        end

        field :find_by, :select do
          required true
          options fn state -> state.defaults[:find_choices] || [] end
          visible @import

          ui do
            label fn -> dgettext("mishka_gervaz", "Find a row by") end
          end
        end

        field :try_first, :toggle do
          visible @import

          ui do
            label fn -> dgettext("mishka_gervaz", "Try it first") end

            description fn ->
              dgettext(
                "mishka_gervaz",
                "Reads the file and says what would change. Nothing is saved."
              )
            end

            span 2
          end
        end
      end

      groups do
        group :request do
          fields [
            :task,
            :rows,
            :format,
            :columns,
            :keep_ids,
            :link,
            :existing,
            :find_by,
            :try_first
          ]

          ui do
            columns 2
          end
        end
      end

      presentation do
        ui_adapter MishkaCommerceWeb.UIAdapter
        template MishkaCommerceWeb.FormTemplates.Cards
      end
    end
  end

  actions do
    defaults [:read]

    create :ask do
      description "What is asked for. Nothing is saved."

      accept [
        :task,
        :rows,
        :format,
        :columns,
        :keep_ids,
        :link,
        :existing,
        :find_by,
        :try_first
      ]

      validate attribute_does_not_equal(:columns, []) do
        where attribute_equals(:task, :export)
        message dgettext_noop("errors", "Pick at least one column.")
      end

      validate present(:link) do
        where attribute_equals(:task, :import)
        message dgettext_noop("errors", "is required")
      end

      validate match(:link, ~r"\Ahttps://\S+\z") do
        where [attribute_equals(:task, :import), present(:link)]
        message dgettext_noop("errors", "A web address that starts with https://.")
      end

      manual fn changeset, _context -> Ash.Changeset.apply_attributes(changeset) end
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :task, :atom,
      public?: true,
      allow_nil?: false,
      default: :export,
      constraints: [one_of: [:export, :import]]

    attribute :rows, :atom,
      public?: true,
      allow_nil?: false,
      default: :all,
      constraints: [one_of: [:all, :shown, :ticked, :one]]

    attribute :format, :string, public?: true, allow_nil?: false, default: "csv"
    attribute :columns, {:array, :string}, public?: true, default: []
    attribute :keep_ids, :boolean, public?: true, allow_nil?: false, default: true
    attribute :link, :string, public?: true, constraints: [max_length: 2_000]

    attribute :existing, :atom,
      public?: true,
      allow_nil?: false,
      default: :both,
      constraints: [one_of: [:both, :add, :update]]

    attribute :find_by, :string, public?: true, allow_nil?: false, default: "id"
    attribute :try_first, :boolean, public?: true, allow_nil?: false, default: true
  end

  @doc "Whether the form in `state` takes rows out: what it is until \"Import\" is picked."
  @spec export?(map()) :: boolean()
  def export?(state), do: not import?(state)

  @doc "Whether the form in `state` brings rows in."
  @spec import?(map()) :: boolean()
  def import?(%{form: %Phoenix.HTML.Form{} = form}),
    do: to_string(Phoenix.HTML.Form.input_value(form, :task)) == "import"

  def import?(_not_drawn_yet), do: false
end
