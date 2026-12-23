# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Condition do
  @moduledoc """
  What a plugin's condition of a group that fills itself must say, whatever the group is of: how a seller fills it in, and
  the question the database is asked. `MishkaCommerce.Plugin.SegmentField` and `MishkaCommerce.Plugin.CollectionRule` take it as
  a Spark fragment beside `MishkaCommerce.Plugin.Base`:

      use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base, MishkaCommerce.Plugin.Condition]
  """

  use Spark.Dsl.Fragment, of: GuardedStruct
  import GuardedStruct, only: [guardedstruct: 2]

  guardedstruct gettext: MishkaCmsCore.Gettext do
    callback :asks, [site_id :: String.t()], map(),
      doc:
        "What a seller fills in: `kind` (`:number`, `:money`, `:text`, `:choice`, `:none`) with its `ops`, `choices`, `unit`, `min`, `max` and `decimals`, as `MishkaCommerceWeb.FieldTypes.RuleRows` takes them."

    callback :holds, [op :: String.t() | nil, value :: term(), site_id :: String.t()], term(),
      doc:
        "The Ash expression that is true for who, or what, fits. A `:number` comes as an integer, or as a `Decimal` when `asks/1` has `decimals`."
  end
end
