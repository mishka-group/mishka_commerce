# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Settled do
  @moduledoc "Takes the pieces of a parcel off the shelf that left while the shelf had fewer, once somebody counted it (`MishkaCommerce.Delivery.Leaving`)."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Changes.Happens
  alias MishkaCommerce.Delivery.Leaving

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> Changeset.before_action(fn changeset -> changeset |> Happens.locked() |> elem(1) end)
    |> Changeset.after_action(fn _changeset, parcel -> Leaving.moved(parcel, :packed, actor) end)
  end
end
