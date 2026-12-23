# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Told do
  @moduledoc """
  What a plugin's resource defines to read as sentences in "Last changes" on the Settings page. A resource that names
  `MishkaCommerce.EventLog` in its `events` block is told there:

      @behaviour MishkaCommerce.Store.Told

      @impl true
      def told(:create, _data, name), do: gettext("The gift card {$name} was made", name: name)
      def told(:update, _data, name), do: gettext("The gift card {$name} was changed", name: name)

      @impl true
      def told_in, do: gettext("Gift cards")

  `name` is the record's public `label` or `name`, and `nil` when it has none or is gone. The test kit fails a resource
  with an action that has no sentence: `MishkaCommerce.Test.Assertions.assert_in_words/1`.
  """

  @doc "What the action did, as one sentence, from the values it was given (string keys)."
  @callback told(action :: atom(), data :: map(), name :: String.t() | nil) :: String.t() | nil

  @doc "The area of the shop it belongs to, under the sentence."
  @callback told_in() :: String.t()
end
