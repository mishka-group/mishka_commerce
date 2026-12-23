# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Changes.TextLanguages do
  @moduledoc """
  Keeps each text of a collection under the code of its language as the CMS writes it
  (`MishkaCommerce.Resources.Types.Language.known/1`), so what was sent as `PT_br` is found by who reads `pt-BR`.
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias MishkaCommerce.Resources.Types.Language

  @impl true
  def change(changeset, _opts, _context) do
    case Changeset.fetch_change(changeset, :texts) do
      {:ok, [_ | _] = texts} ->
        Changeset.force_change_attribute(changeset, :texts, Enum.map(texts, &kept/1))

      _no_texts ->
        changeset
    end
  end

  defp kept(%{language: "" <> code} = text), do: %{text | language: Language.known(code)}
  defp kept(%{"language" => "" <> code} = text), do: %{text | "language" => Language.known(code)}
  defp kept(text), do: text
end
