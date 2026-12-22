# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Dev.Sample do
  @moduledoc """
  A store of the sample world opened on a site, as an area's samples are given it
  (`MishkaCommerce.Dev.Samples`).
  """

  use GuardedStruct

  guardedstruct do
    field :site_id, String.t(), enforce: true, doc: "The site it is, and the tenant of its rows."
    field :store, struct(), enforce: true, doc: "Its `MishkaCommerce.Dev.SampleStore`."

    field :people, map(),
      enforce: true,
      doc: "Who works in it, by their key in `team.json`: `people` of `nora`."

    field :actor, struct(),
      enforce: true,
      doc: "Its owner, who holds the whole shop: every row is made as them."

    field :now, DateTime.t(),
      enforce: true,
      doc: "The moment the data's \"ago\" counts back from, one for a whole run."

    field :progress, (String.t() -> term()),
      enforce: true,
      doc: "Writes a line of the seed's log."
  end
end
