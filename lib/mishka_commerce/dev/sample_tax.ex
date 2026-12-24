# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Dev.SampleTax do
  @moduledoc """
  A tax service of the sample world (`MishkaCommerce.Dev.Samples`), written as another package writes one: one rate for every order,
  which the store fills in on the page Extend. With it an order with tax can be made on a developer's machine without a provider's account.

  Three things keep it out of a real shop: it joins on a development build of the CMS alone (`modules/0`), so a production build never has
  it, not even in its list; it says that it is off on any other build, whoever turned it on; and it is off in every store. Only the
  samples turn it on, for the store `kiln`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaCommerce.Plugin.TaxService,
    key: "mishka_samples.fixed_tax",
    label: gettext_noop("Sample tax, never for a real shop"),
    summary: gettext_noop("One rate for every order, to try a taxed order without a provider."),
    maker: "The sample shop",
    mark: %{icon: "beaker", colour: "#e6f6ee", ink: "#177a53"},
    on_by_default: false,
    settings: MishkaCommerce.Dev.SampleTax.Rate,
    priority: 10

  alias MishkaCmsCore.Settings
  alias MishkaCommerce.{Amount, Plugins}
  alias MishkaCommerce.Dev.{Sample, Samples}
  alias MishkaCommerce.Pay.TaxAnswer

  @key "mishka_samples.fixed_tax"
  @store "kiln"

  defmodule Rate do
    @moduledoc "What a store fills in."
    use GuardedStruct

    guardedstruct do
      field :percent, integer(),
        default: 10,
        derives: "validate(integer, min_len=0, max_len=50)",
        hint: "Of every price, from 0 to 50"
    end
  end

  @doc "The modules of the plugin, on a development build. None on any other."
  @spec modules() :: [module()]
  def modules, do: if(dev?(), do: [__MODULE__], else: [])

  defp dev?, do: Application.get_env(:mishka_cms_core, :env_dev?) == true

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

  @impl true
  def state(_site_id) do
    if dev?(),
      do: :on,
      else: {:off, gettext("The sample tax works on a developer's machine alone.")}
  end

  @impl true
  def basis(site_id), do: percent(site_id)

  @impl true
  def calculate(%{lines: lines, delivery: delivery, in_prices: in_prices} = request) do
    percent = percent(request.site_id)
    tax = &tax(&1, percent, in_prices)
    taxed = for line <- lines, do: %{reference: line.reference, tax: tax.(line.amount)}
    delivery = if delivery, do: tax.(delivery)
    parts = Enum.reject([delivery | Enum.map(taxed, & &1.tax)], &is_nil/1)

    TaxAnswer.builder(%{
      site_id: request.site_id,
      currency: request.currency,
      in_prices: in_prices,
      lines: taxed,
      delivery: delivery,
      tax: Amount.total(parts, request.currency)
    })
  end

  @impl true
  def record(_answer, _reference), do: :ok

  defp tax(amount, percent, false), do: Amount.percent(amount, percent)

  defp tax(amount, percent, true),
    do: amount |> Money.mult!(percent) |> Money.div!(100 + percent) |> Amount.round()

  defp percent(site_id) do
    case Plugins.settings(__MODULE__, site_id) do
      %{percent: percent} when is_integer(percent) -> percent
      _not_filled_in -> struct(Rate).percent
    end
  end
end
