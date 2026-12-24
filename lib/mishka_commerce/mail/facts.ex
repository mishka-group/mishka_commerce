# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Facts do
  @moduledoc """
  What `MishkaCommerce.Mail.post/3` is told: what the email is about, and to whom it goes when that is not in the order or the
  customer.

  `once` keeps it from going twice. With an `order_id` or a `customer_id` the address, the name, the language and the phone are
  theirs, and what is given here goes first. A test order never gives its buyer's address, whatever is given.
  """

  use GuardedStruct

  guardedstruct authorized_fields: true do
    field :once, String.t(),
      enforce: true,
      derives: "validate(string, not_empty, max_len=200)",
      doc: "What it is about: the id of an order, of a cart, or that with a number."

    field :order_id, String.t(), derives: "validate(optional=[uuid])"
    field :customer_id, String.t(), derives: "validate(optional=[uuid])"
    field :shipment_id, String.t(), derives: "validate(optional=[uuid])"
    field :request_id, String.t(), derives: "validate(optional=[uuid])"
    field :cart_id, String.t(), derives: "validate(optional=[uuid])"

    field :by_hand, boolean(),
      default: false,
      doc: "Whether a person sends it, whatever the switch says of its going by itself."

    field :to, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=320])"
    field :name, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=200])"
    field :phone, String.t(), derives: "validate(optional=[string, max_len=40])"
    field :language, String.t(), derives: "validate(optional=[string, max_len=35])"

    field :link, String.t(),
      validator: {__MODULE__, :link},
      doc: "Where its button goes, for an email Commerce does not know the address of."

    dynamic_field :words,
      default: %{},
      doc: "What stands for the words in braces of its text, as `%{\"days\" => \"3 days\"}`."
  end

  @doc false
  @spec link(atom(), term()) :: {:ok, atom(), term()} | {:error, atom(), String.t()}
  def link(field, link) do
    if is_nil(link) or
         (is_binary(link) and byte_size(link) <= 2000 and link =~ ~r{\Ahttps?://[^\s<>"]+\z}),
       do: {:ok, field, link},
       else: {:error, field, "is not a whole address"}
  end
end
