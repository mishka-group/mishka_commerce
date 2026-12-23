# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Pay.TaxPlace do
  @moduledoc "The cells and the choices of \"Where the store collects tax\" (`MishkaCommerce.Pay.Fragments.TaxPlaces`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Pay.Trouble
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.FieldTypes.Countries
  alias Phoenix.HTML.Form

  @by_region ~w(US CA)

  @doc "The place: the country, and its state or province."
  @spec place(map()) :: Phoenix.LiveView.Rendered.t()
  def place(%{country: country} = place) do
    assigns = %{__changed__: nil, code: country, name: name(place)}

    ~H"""
    <span class="flex min-w-0 items-center gap-2.5">
      <span
        aria-hidden="true"
        class={[
          "flex size-[30px] flex-none items-center justify-center rounded-[9px] bg-[#f2f1fc] text-[10.5px] font-bold text-[#4f4bcc]",
          Components.mono_font()
        ]}
      >
        {@code}
      </span>
      <span class="min-w-0 text-[12.5px] font-bold text-[#17161a]">{@name}</span>
    </span>
    """
  end

  @doc "The name of a place in the reader's language."
  @spec name(%{:country => String.t(), :region => String.t() | nil, optional(atom()) => any()}) ::
          String.t()
  def name(%{country: country, region: region}) when is_binary(region),
    do: "#{Countries.name(country)}, #{region}"

  def name(%{country: country}), do: Countries.name(country)

  @doc "The store's number there."
  @spec number(String.t() | nil) :: Phoenix.LiveView.Rendered.t()
  def number(number) do
    assigns = %{__changed__: nil, number: number}

    ~H"""
    <span :if={@number} dir="ltr" class={["text-[11px] text-[#3a382f]", Components.mono_font()]}>{@number}</span>
    <span :if={!@number} class="text-[11px] font-medium text-[#6f6d68]">{gettext("not typed yet")}</span>
    """
  end

  @doc "How far the store is there, and what is in the way."
  @spec state(map()) :: Phoenix.LiveView.Rendered.t()
  def state(place) do
    assigns = %{__changed__: nil, pill: pill(place), why: why(place)}

    ~H"""
    <span class="flex min-w-0 flex-col items-start gap-1">
      <Components.pill entry={@pill} />
      <span :if={@why} class="text-[11px] font-medium text-[#6f6d68]">{@why}</span>
    </span>
    """
  end

  defp pill(%{state: :collecting, started_at: at}),
    do: Design.pill(:ok, gettext("Since {$date}", date: Localized.date(at)))

  defp pill(%{state: state, trouble: trouble}) do
    case {state, trouble != nil and not Trouble.passes?(trouble)} do
      {:starting, true} -> Design.pill(:bad, gettext("Could not start"))
      {:starting, false} -> Design.pill(:warn, gettext("Being asked for"))
      {_state, true} -> Design.pill(:bad, gettext("Could not stop"))
      {_state, false} -> Design.pill(:warn, gettext("Being stopped"))
    end
  end

  defp why(%{trouble: nil}), do: nil

  defp why(%{trouble: trouble}) do
    if Trouble.passes?(trouble),
      do: gettext("The tax service has not answered yet. It is asked again by itself."),
      else: Trouble.sentence(trouble)
  end

  @doc "Every country to pick from, by its name."
  @spec countries() :: [{String.t(), String.t()}]
  def countries,
    do:
      Countries.codes() |> Enum.map(&{Countries.name(&1), &1}) |> Localized.sort_by(&elem(&1, 0))

  @doc "Whether the tax of the picked country is a region's too."
  @spec region?(map()) :: boolean()
  def region?(%{form: %Form{} = form}), do: Form.input_value(form, :country) in @by_region
  def region?(_state), do: false

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty,
    do:
      gettext(
        "Add a place once the store has to collect tax there. Ask your accountant where that is."
      )
end
