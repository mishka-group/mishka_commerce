# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Catalogue.Holds do
  @moduledoc """
  Whether a variant may go. An open order, units held at a checkout or units on a shelf keep it: the area
  that knows says so with a holder, `{module, function}`, listed in `holders/0`:

      def held(variant_ids, site_id) do
        case open_lines?(variant_ids, site_id) do
          true -> {:refuse, dgettext_noop("errors", "is in an open order")}
          false -> :ok
        end
      end

  Every holder is asked before a product is deleted and before a variant is taken off one, in the
  store's own transaction. A holder answers in one query for all the ids.

  A test adds one of its own through the call's context, `context: %{holders: [fun]}`, which can only
  refuse more.
  """

  @typedoc "What says whether a variant is held."
  @type holder :: {module(), atom()} | ([String.t()], String.t() -> :ok | {:refuse, String.t()})

  # The orders area (lane 5.2) adds its own.
  @holders [{MishkaCommerce.Stock, :keeps}]

  @doc "The areas that hold variants."
  @spec holders() :: [holder()]
  def holders, do: @holders

  @doc "`:ok` when nobody holds the variants, else the first sentence against it."
  @spec free([String.t()], String.t(), [holder()]) :: :ok | {:refuse, String.t()}
  def free(variant_ids, site_id, more \\ []) do
    Enum.reduce_while(holders() ++ more, :ok, fn holder, :ok ->
      case ask(holder, variant_ids, site_id) do
        :ok -> {:cont, :ok}
        {:refuse, sentence} -> {:halt, {:refuse, sentence}}
      end
    end)
  end

  defp ask({module, function}, ids, site_id), do: apply(module, function, [ids, site_id])
  defp ask(holder, ids, site_id) when is_function(holder, 2), do: holder.(ids, site_id)
end
