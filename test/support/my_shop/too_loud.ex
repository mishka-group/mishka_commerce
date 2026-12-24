# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.TooLoud do
  @moduledoc "A reason to send headphones back, in the first week."

  use MishkaCommerce.Plugin.ReturnReason,
    key: "my_shop.too_loud",
    label: "It is too loud",
    summary: "For headphones and speakers, in the first week.",
    icon: "bell",
    tone: :warn

  @impl true
  def refuse(%{days: days}, _site_id) when is_integer(days) and days > 7,
    do: "Too loud can be said in the first week."

  def refuse(_line, _site_id), do: nil
end
