# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.Refusal do
  @moduledoc """
  Why an action a page ran itself, with no form to draw its errors, was refused, as one sentence for a toast:

      case MishkaCommerce.pause_store(profile, actor: actor) do
        {:ok, _profile} -> ...
        {:error, error} -> Toast.push(socket, :error, Refusal.sentence(error))
      end

  It is the sentence of the first validation or plugin that refused. Anything else (a lost connection, a broken row) is
  "This could not be saved. Try again.": what it says is for the log.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.{InvalidArgument, InvalidAttribute, InvalidChanges}

  @doc "The sentence of `error`."
  @spec sentence(term()) :: String.t()
  def sentence(%Ash.Error.Forbidden{}), do: gettext("You may not do this.")

  def sentence(%{errors: errors}) when is_list(errors),
    do: Enum.find_value(errors, unknown(), &said/1)

  def sentence(_unknown), do: unknown()

  defp said(%module{message: message, vars: vars})
       when module in [InvalidArgument, InvalidAttribute, InvalidChanges] and is_binary(message) do
    case String.contains?(message, "{") and vars == [] do
      true -> message
      false -> Gettext.dgettext(MishkaCmsCore.Gettext, "errors", message, Map.new(vars))
    end
  end

  defp said(_another), do: nil

  defp unknown, do: gettext("This could not be saved. Try again.")
end
