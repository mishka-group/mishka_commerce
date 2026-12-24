# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Delivery.Changes.Opened do
  @moduledoc "Opens a parcel whose order just ended. The order is locked already, by what ended it."

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Delivery.Changes.Happens

  @impl true
  def change(changeset, _opts, %{actor: actor}) do
    changeset
    |> Changeset.set_context(%{commerce_parcel_asked: :told})
    |> Changeset.before_action(fn changeset ->
      changeset
      |> Changeset.force_change_attribute(:label_wanted_at, nil)
      |> AshStateMachine.transition_state(:opened)
    end)
    |> Changeset.after_action(&Happens.told(&1, &2, :packed, :opened, actor))
  end
end
