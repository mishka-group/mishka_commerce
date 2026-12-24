# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0
defmodule MishkaCommerce.Dev.CareCard do
  @moduledoc """
  A small plugin of the sample world (`MishkaCommerce.Dev.Samples`), written as another package writes one, so the page Extend has
  a switch to press and a form to fill in on a developer's machine: a card on an order that says how the bought things are cared for.

  It joins on a development build of the CMS alone (`modules/0`), and is off in every store. Only the samples turn it on, for the store
  `kiln`. A production build never has it, not even in its list.
  """

  use MishkaCommerce.Slot,
    place: MishkaCommerce.Events.order_side(),
    key: "mishka_samples.care_card",
    label: "Care card (a sample)",
    summary: "Shows how to care for what was bought, beside an order.",
    maker: "The sample shop",
    mark: %{icon: "info", colour: "#e6f6ee", ink: "#177a53"},
    on_by_default: false,
    settings: MishkaCommerce.Dev.CareCard.Words,
    render: {MishkaCommerce.Dev.CareCard.Look, :card},
    order: 900

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Plugins

  @key "mishka_samples.care_card"
  @store "kiln"

  defmodule Words do
    @moduledoc "What a store writes on the card."
    use GuardedStruct

    guardedstruct do
      field :text, String.t(),
        default: "Wash it by hand, and let it dry before you put it away.",
        derives: "sanitize(strip_tags, trim) validate(string, max_len=300)",
        hint: "One or two sentences"
    end
  end

  defmodule Look do
    @moduledoc "Draws the card."
    use Phoenix.Component
    use Gettext, backend: MishkaCmsCore.Gettext

    alias MishkaCommerce.Dev.CareCard
    alias MishkaCommerceWeb.Components

    @doc "The card, with the text of the store."
    @spec card(map()) :: Phoenix.LiveView.Rendered.t()
    def card(%{record: %{site_id: site_id}} = assigns) do
      assigns = assign(assigns, :text, CareCard.text(site_id))

      ~H"""
      <section class={[Components.surface(), "p-5"]} data-testid="commerce-sample-care-card">
        <Components.card_head title={gettext("How to care for it")} class="" />
        <p class="m-0 mt-2 text-[12.5px] font-medium text-[#3a382f]"><bdi>{@text}</bdi></p>
      </section>
      """
    end
  end

  @doc "The modules of the plugin, on a development build. None on any other."
  @spec modules() :: [module()]
  def modules,
    do: if(Application.get_env(:mishka_cms_core, :env_dev?) == true, do: [__MODULE__], else: [])

  @doc "Turns it on for the store of the samples that has it. The switch of a store that touched it stays."
  @spec run(Sample.t()) :: Samples.filled()
  def run(%Sample{store: %{key: @store}, site_id: site_id, actor: actor}) do
    case Settings.get("commerce.plugin.#{@key}.on", :untouched, site_id) do
      :untouched ->
        {:ok, _on?} = Plugins.switch(actor, @key, true, site_id)
        %{made: 1, kept: 0}

      _somebody_chose ->
        %{made: 0, kept: 1}
    end
  end

  def run(_another_store), do: %{made: 0, kept: 0}

  @doc "What the card of the store says."
  @spec text(String.t()) :: String.t()
  def text(site_id) do
    case Plugins.settings(__MODULE__, site_id) do
      %{text: text} when is_binary(text) and text != "" -> text
      _not_filled_in -> struct(Words).text
    end
  end
end
