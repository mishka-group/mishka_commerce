# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Area do
  @moduledoc "The custom area: custom fields and rules. What it adds to the extension (`MishkaCommerce.Area`)."

  @behaviour MishkaCommerce.Area

  @impl true
  def topics, do: ["fields"]
end
