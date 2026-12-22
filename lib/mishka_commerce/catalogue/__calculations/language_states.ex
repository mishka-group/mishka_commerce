# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Calculations.LanguageStates do
  @moduledoc """
  How far a product is in each language of its site: `%{"en" => :live, "es" => :draft,
  "ja" => :not_translated}`. The main language goes with the product: it is live when the product is.
  """

  use Ash.Resource.Calculation

  alias MishkaCmsCore.Runtime.Languages

  @impl true
  def load(_query, _opts, _context), do: [:site_id, :status, texts: [:language, :state]]

  @impl true
  def calculate(products, _opts, _context), do: Enum.map(products, &states/1)

  defp states(%{site_id: site_id, status: status, texts: texts}) do
    [main | others] = Languages.site(site_id)
    held = Map.new(texts, &{&1.language, &1.state})

    others
    |> Map.new(&{&1, Map.get(held, &1, :not_translated)})
    |> Map.put(main, main(status))
  end

  defp main(:live), do: :live
  defp main(_status), do: :draft
end
