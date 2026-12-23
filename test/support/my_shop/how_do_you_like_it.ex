# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MyShop.HowDoYouLikeIt do
  @moduledoc "Asks a buyer how they like what they bought, a while after it arrived."

  use MishkaCommerce.Plugin.Email,
    key: "my_shop.review",
    label: "How do you like it?",
    summary: "Seven days after delivery",
    icon: "star",
    group: "buyers",
    button: "Write a review",
    advert: true

  @impl true
  def texts do
    %{
      "en" => %{
        heading: "How do you like it, {name}?",
        text: "Two minutes of your time help the next buyer a lot."
      },
      "es" => %{
        heading: "¿Qué te ha parecido, {name}?",
        text: "Dos minutos de tu tiempo ayudan mucho al próximo cliente."
      }
    }
  end
end
