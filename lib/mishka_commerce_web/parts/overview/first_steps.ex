# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Overview.FirstSteps do
  @moduledoc """
  What a new store does before its first order (`MishkaCommerce.Numbers.Cards.first_steps/1`), in the place of charts that have
  nothing to draw: each step with its page, and those that are done with a mark.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerceWeb.{Components, Design}

  attr(:steps, :list, required: true)

  @doc "Draws the steps, the first that is not done the strongest."
  @spec steps(map()) :: Phoenix.LiveView.Rendered.t()
  def steps(assigns) do
    next = Enum.find_value(assigns.steps, fn {key, done?} -> if(!done?, do: key) end)
    assigns = assign(assigns, next: next, left: Enum.count(assigns.steps, &(!elem(&1, 1))))

    ~H"""
    <Components.card
      title={
        if(@left == 0, do: gettext("Your shop is ready"), else: gettext("Before your first order"))
      }
      sub={
        if(@left == 0,
          do: gettext("The numbers of the shop show here with its first order."),
          else:
            gettext("Do these in any order. The numbers of the shop show here with its first order.")
        )
      }
      icon="flag"
      testid="commerce-overview-first-steps"
    >
      <ol class="m-0 flex list-none flex-col gap-2.5 p-0">
        <li
          :for={{key, done?} <- @steps}
          class={[
            "relative flex items-center gap-3.5 rounded-xl border px-4 py-3",
            (key == @next && "border-[#b9b6f2] bg-[#f7f6fe]") || "border-[#ecebe6]"
          ]}
          data-testid={"commerce-overview-step-#{key}"}
        >
          <Components.tile
            icon={if(done?, do: "check", else: icon(key))}
            tone={if(done?, do: :ok, else: :info)}
          />
          <span class="min-w-0 flex-1">
            <.link
              navigate={to(key)}
              class="block text-[13px] font-bold text-[#17161a] no-underline after:absolute after:inset-0 after:content-['']"
            >
              {title(key)}
            </.link>
            <span class="block text-[12px] font-medium text-[#6f6d68]">{help(key)}</span>
          </span>
          <Components.pill :if={done?} entry={Design.pill(:ok, gettext("Done"))} />
          <Components.glyph
            :if={!done?}
            name="chevr"
            size={16}
            class="text-[#6f6d68] rtl:-scale-x-100"
          />
        </li>
      </ol>
    </Components.card>
    """
  end

  defp icon(:products), do: "box"
  defp icon(:delivery), do: "truck"
  defp icon(:payments), do: "card"
  defp icon(:open), do: "store"

  defp title(:products), do: gettext("Put a product on sale")
  defp title(:delivery), do: gettext("Say what a delivery costs")
  defp title(:payments), do: gettext("Choose how buyers pay")
  defp title(:open), do: gettext("Open the store")

  defp help(:products), do: gettext("A name, a price and a photo are enough to start.")
  defp help(:delivery), do: gettext("Buyers cannot order what has to be sent before that.")
  defp help(:payments), do: gettext("A card, a bank transfer, or cash when it is delivered.")
  defp help(:open), do: gettext("Until then you see the shop and nobody can buy.")

  defp to(:products), do: "/admin/dashboard/commerce/products"
  defp to(:delivery), do: "/admin/dashboard/commerce/shipping"
  defp to(:payments), do: "/admin/dashboard/commerce/payments"
  defp to(:open), do: "/admin/dashboard/commerce/settings"
end
