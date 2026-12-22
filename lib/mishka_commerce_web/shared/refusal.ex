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

  `MishkaGervaz.Errors` words it, as it does on a form. This picks what a person may read: the first error of a
  validation or a plugin. Anything else (a lost connection, a row that is gone) is "This could not be saved. Try
  again.": what it says is for the log.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Error.Changes.{InvalidArgument, InvalidAttribute, InvalidChanges, Required}
  alias MishkaGervaz.Errors

  @told [InvalidArgument, InvalidAttribute, InvalidChanges, Required]

  @doc "The sentence of `error`, its field named as `resource` labels it."
  @spec sentence(term(), module() | nil) :: String.t()
  def sentence(error, resource \\ nil)

  def sentence(%Ash.Error.Forbidden{} = error, _resource), do: Errors.extract_error_message(error)

  def sentence(%{errors: errors}, resource) when is_list(errors) do
    case Enum.find(errors, &told?/1) do
      nil -> unknown()
      error -> Errors.extract_error_message(error, resource)
    end
  end

  def sentence(_unknown, _resource), do: unknown()

  defp told?(%module{}), do: module in @told
  defp told?(_another), do: false

  defp unknown, do: gettext("This could not be saved. Try again.")
end
