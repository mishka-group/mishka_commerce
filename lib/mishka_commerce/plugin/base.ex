# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Base do
  @moduledoc """
  What a module of every plugin kind declares, whatever the kind: its key, the words a page shows for
  it, its settings, and how the store's switch treats it. A kind's contract takes it as a Spark
  fragment and adds its own fields and callbacks (`MishkaCommerce.Plugin`):

      use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  The text is translated with the core's backend, `MishkaCmsCore.Gettext`.

  A plugin of several modules says what is true of all of them once, in the module whose `key` is the plugin's: its name, its
  `mark`, who made it, its settings.
  """

  use Spark.Dsl.Fragment, of: GuardedStruct
  import GuardedStruct, only: [guardedstruct: 2]

  guardedstruct gettext: MishkaCmsCore.Gettext do
    field :key, String.t(),
      enforce: true,
      derives: "validate(string, regex=^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)?$)",
      doc:
        "Unique within its kind; another extension's starts with its own name and a dot (`my_shop.zone_rate`)."

    field :label, String.t(), enforce: true, translate: true, doc: "The name a page shows."

    field :summary, String.t(),
      enforce: true,
      translate: true,
      doc: "One sentence on what it does."

    field :plugin, String.t(),
      derives: "validate(string, regex=^[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)?$)",
      doc:
        "The plugin it is a part of, when several modules are switched on and off together. Its own key when left out."

    field :on_by_default, boolean(),
      default: true,
      derives: "validate(boolean)",
      doc: "Whether a store that never touched the switch has it on."

    field :priority, integer(),
      default: 100,
      derives: "validate(integer)",
      doc: "Where it comes among the plugins of its event, low first."

    field :settings, module(),
      doc:
        "The guarded_struct module of its own settings, or nil. A store fills them in on the plugin's page."

    field :always_on, boolean(),
      default: false,
      derives: "validate(boolean)",
      doc: "Whether no store may turn it off, for a plugin another part of the shop stands on."

    field :maker, String.t(),
      derives: "validate(string, max_len=60)",
      doc: "Who made it, as the pages Extend and One plugin say it."

    sub_field :mark, struct(), doc: "What it is drawn with on Extend and on its own page." do
      field :image, String.t(),
        derives: "validate(string, regex=^/[A-Za-z0-9_][A-Za-z0-9_./-]*$)",
        doc: "Its own picture, a path the site serves. It is drawn before the icon."

      field :icon, String.t(),
        default: "puzzle",
        derives: "validate(string, max_len=60)",
        doc: "An icon of Commerce or a `hero-` one."

      field :colour, String.t(),
        derives: "validate(string, regex=^#[0-9a-fA-F]{6}$)",
        doc: "The colour of the tile."

      field :ink, String.t(),
        derives: "validate(string, regex=^#[0-9a-fA-F]{6}$)",
        doc: "The colour of the icon on it."
    end
  end
end
