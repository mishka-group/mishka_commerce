# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.FieldKind do
  @moduledoc """
  A kind of custom field of a plugin's own, beside text, a number, a date and the others a store has
  (`MishkaCommerce.Custom.Kinds`): a colour, a point on a map, a licence class.

      defmodule MyShop.Colour do
        use MishkaCommerce.Plugin.FieldKind,
          key: "my_shop.colour",
          label: "Colour",
          summary: "A colour of the shop, such as #5b57d6.",
          icon: "spark"

        @impl true
        def input(_field, _site_id), do: %{as: :text, placeholder: "#5b57d6", max: 7}

        @impl true
        def cast(value, _field, _site_id) do
          if value =~ ~r/^#[0-9a-f]{6}$/,
            do: {:ok, value},
            else: {:error, "needs a colour such as #5b57d6"}
        end

        @impl true
        def said(value, _field, _site_id), do: String.upcase(value)
      end

  `use MishkaCommerce.Test.FieldKindCase, plugin: MyShop.Colour, value: "#5b57d6"` proves one.

  `cast/3` runs on the server for every save, whoever sends it, and answers a **plain value**: a text, a whole number or a
  `true`/`false`. That is what the record keeps and the API gives. What `said/3` answers is drawn as text and never as HTML.

  With the plugin off, its fields leave every form, filter and page of the store, and the records keep their values: they are
  back with the plugin.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(),
      default: "sliders",
      derives: "validate(string, regex=^[a-z][a-z0-9-]{0,79}$)",
      doc: "The icon of the kind: one of Commerce's, or a class of the core's icon library."

    field :sorts_as, atom(),
      default: :text,
      derives: "validate(enum=Atom[text::number])",
      doc: "How the database puts its values in order: by letter, or as numbers."

    callback :input, [field :: map(), site_id :: String.t()], map(),
      doc:
        "How a form asks for it: `as` (`:text`, `:number`, `:switch`, `:date` or `:choice`), with `placeholder`, `help`, `max` and, for a choice, `choices` as `[{label, value}]`."

    callback :cast,
             [value :: term(), field :: map(), site_id :: String.t()],
             {:ok, String.t() | integer() | boolean()} | {:error, String.t()},
             doc:
               "The value as the record keeps it, or what is wrong with it, to end a sentence that starts with the name of the field."

    callback :said, [value :: term(), field :: map(), site_id :: String.t()], String.t(),
      doc: "The value as a person reads it, in the language they read."
  end

  @doc "The event the kinds join."
  @spec event() :: String.t()
  def event, do: MishkaCommerce.Events.fields_kinds()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: MishkaCommerce.Plugin.joins(event(), opts)
end
