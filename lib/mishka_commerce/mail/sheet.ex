# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Sheet do
  @moduledoc """
  An email with everything said and nothing left to work out: every field is text for its reader, in one language. The two
  renderers, `MishkaCommerce.Mail.Html` and `MishkaCommerce.Mail.Plain`, only lay it out, and so does the preview of the page
  Emails, so what a seller sees is what goes out.

  ```text
  Sheet
  ├── language, subject, heading, greeting, text
  ├── test          the line that says that it is a test, or none
  ├── lines         what was bought          name, note, quantity, amount (not of a parcel), photo, color
  ├── rows          label and value          strong for the total
  ├── code          label and value
  ├── button        label and href
  ├── store         name, address, logo, color, ink, reply
  └── stop          why, label and href      only when it can be stopped
  ```
  """

  use GuardedStruct

  guardedstruct authorized_fields: true do
    field :language, String.t(), enforce: true
    field :subject, String.t(), enforce: true
    field :heading, String.t(), enforce: true
    field :greeting, String.t()
    field :text, String.t(), enforce: true
    field :test, String.t()

    sub_field :lines, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :name, String.t(), enforce: true
      field :note, String.t()
      field :quantity, String.t(), enforce: true
      field :amount, String.t(), doc: "What it cost. None for what is in a parcel."
      field :photo, String.t(), doc: "The whole address of its picture."
      field :color, String.t(), default: "#e7e5de"
    end

    sub_field :rows, list(struct()), structs: true, authorized_fields: true, default: [] do
      field :label, String.t(), enforce: true
      field :value, String.t(), enforce: true
      field :strong, boolean(), default: false
    end

    sub_field :code, struct(), authorized_fields: true do
      field :label, String.t(), enforce: true
      field :value, String.t(), enforce: true
    end

    sub_field :button, struct(), authorized_fields: true do
      field :label, String.t(), enforce: true
      field :href, String.t(), enforce: true
    end

    sub_field :store, struct(), authorized_fields: true, enforce: true do
      field :name, String.t(), enforce: true
      field :address, String.t(), enforce: false
      field :logo, String.t(), enforce: false, doc: "The whole address of its logo."
      field :color, String.t(), enforce: true
      field :ink, String.t(), enforce: true
      field :reply, String.t(), enforce: true, doc: "That an answer reaches the store."
    end

    sub_field :stop, struct(), authorized_fields: true do
      field :why, String.t(), enforce: true
      field :label, String.t(), enforce: true
      field :href, String.t(), enforce: true

      field :at_once, String.t(),
        enforce: true,
        doc: "What a mail program sends its one click to."
    end
  end
end
