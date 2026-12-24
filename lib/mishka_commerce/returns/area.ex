# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Area do
  @moduledoc "The returns area: what a buyer sends back, why, and what they get for it."

  @behaviour MishkaCommerce.Area

  alias MishkaCommerce.Returns.{Reasons, Rules, Ways}

  @impl true
  def plugins do
    [
      Reasons.Faulty,
      Reasons.Damaged,
      Reasons.NotAsDescribed,
      Reasons.Mistake,
      Reasons.ChangedMind,
      Reasons.TooLate,
      Ways.Label,
      Ways.Shop,
      Ways.Keep
    ]
  end

  @impl true
  def settings, do: Rules.settings()
end
