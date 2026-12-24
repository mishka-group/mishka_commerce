# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Returns.ReturnFields do
  @moduledoc """
  What the forms of returns offer. The page reads it as it is drawn, and hands it over in the `defaults` of the form (`ask/2`, `way/1`,
  `reason/2`, `rules/1`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Catalogue.Looks
  alias MishkaCommerce.Helpers.Bidi
  alias MishkaCommerce.Returns.{Delivered, Reasons, Rules, RulesForm, Ways}
  alias MishkaCommerceWeb.Parts.Returns.ReturnWords

  @icons ~w(undo warn box tag cart clock gift heart star eye flag ruler)

  @doc "The defaults of the form that writes a return of `order` down, or nil when its buyer has nothing left to send back."
  @spec ask(struct()) :: map() | nil
  def ask(%{id: id, site_id: site_id} = order) do
    %{pieces: pieces} = Delivered.of(order)

    case Enum.filter(pieces, &(&1.left > 0)) do
      [] ->
        nil

      left ->
        %{
          about: id,
          store: site_id,
          pieces: for(piece <- left, do: {called(piece), piece.line.id}),
          units: units(left),
          reasons:
            for(one <- Reasons.all(site_id), do: {ReturnWords.translated(one.label), one.key}),
          wishes: for(one <- Rules.wants(site_id), do: {ReturnWords.wants(one), to_string(one)}),
          ways:
            for(one <- Ways.offered(site_id), do: {ReturnWords.translated(one.label), one.key})
        }
        |> first(:wants, :wishes)
        |> first(:way, :ways)
    end
  end

  # One thing of one line is meant without a word.
  defp units([%{line: %{id: id}, left: 1}]), do: %{id => 1}
  defp units(many), do: Map.new(many, &{&1.line.id, 0})

  defp first(defaults, name, choices) do
    case defaults[choices] do
      [{_label, key} | _others] -> Map.put(defaults, name, key)
      [] -> defaults
    end
  end

  defp called(%{line: line, left: left}) do
    has =
      gettext(
        ".input {$count :number}\n.match $count\none {{the buyer has {$count}}}\n* {{the buyer has {$count}}}",
        count: left
      )

    Bidi.dotted([line.name, line.variant_name, has])
  end

  @doc "The defaults of the form over the postage and the label of a return."
  @spec way(struct()) :: map()
  def way(%{id: id, site_id: site_id, items: items} = return) do
    return
    |> Map.take([:postage, :label_url])
    |> Map.merge(%{about: id, store: site_id, currency: to_string(items.currency)})
  end

  @doc "The defaults of the form over a reason of the store, or over a new one."
  @spec reason(Reasons.t() | nil, String.t()) :: map()
  def reason(nil, site_id), do: %{store: site_id, icon: "undo"}

  def reason(reason, site_id) do
    reason
    |> Map.take([:label, :icon, :colour, :faulty, :hidden])
    |> Map.merge(%{about: reason.key, store: site_id})
  end

  @doc "The defaults of the form over the rules of the store."
  @spec rules(String.t()) :: map()
  def rules(site_id), do: site_id |> RulesForm.now() |> Map.put(:store, site_id)

  @doc false
  def pieces(state), do: state.defaults[:pieces] || []
  @doc false
  def reasons(state), do: state.defaults[:reasons] || []
  @doc false
  def wishes(state), do: state.defaults[:wishes] || []
  @doc false
  def ways(state), do: state.defaults[:ways] || []

  @doc "The icons a reason can have."
  @spec icons() :: [map()]
  def icons, do: for(icon <- @icons, do: %{value: icon, label: icon, icon: icon})

  @doc "The colours a reason can have: those of the palette of tiles."
  @spec colours() :: [{String.t(), String.t()}]
  def colours, do: for(colour <- Looks.palette(nil), do: {colour, colour})
end
