# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.Person do
  @moduledoc """
  What a person of the staff is called wherever a page says who did something: their name, else their email, and
  nothing when nobody is known, as for the system or an account that is gone.

  Who did a thing is told to every colleague who may see the thing. So the two are read as the system, and only
  the words leave: a reader who may not open the CMS's users reads the name and gets no user.
  """

  require Ash.Query

  alias MishkaCmsCore.Accounts.User

  @doc "What `person` is called, or nil."
  @spec called(term()) :: String.t() | nil
  def called(%{name: name}) when is_binary(name) and name != "", do: name
  def called(%{email: email}) when not is_nil(email), do: to_string(email)
  def called(_nobody), do: nil

  @doc "The accounts with what `called/1` reads and no more, for a query's `load`."
  @spec asked() :: Ash.Query.t()
  def asked, do: Ash.Query.select(User, [:id, :name, :email])

  @doc "What each of these accounts is called, by its id."
  @spec called_by_id([String.t() | nil]) :: %{String.t() => String.t()}
  def called_by_id(ids) do
    case ids |> Enum.reject(&is_nil/1) |> Enum.uniq() do
      [] ->
        %{}

      ids ->
        asked()
        |> Ash.Query.filter(id in ^ids)
        |> Ash.read!(authorize?: false, tenant: nil)
        |> Map.new(&{&1.id, called(&1)})
    end
  end
end
