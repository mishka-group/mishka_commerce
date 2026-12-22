# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.StoreField do
  @moduledoc """
  What every gervaz form's store picker shares: its label, the stores it offers and when it stays as the
  page handed it. The field is declared in the form itself:

      field :site_id, :relation do
        resource MishkaCmsCore.Runtime.Site
        restricted true
        show_on :create
        required true
        display_field :name
        search_field :name
        mode :search
        readonly &StoreField.handed?/1
        load &StoreField.stores/2

        ui do
          label &StoreField.label/0
        end
      end

  and the page hands the store it works on, or `nil`, in the form's `defaults`
  (`defaults={%{site_id: @current_user.site_id}}`). So a master on All stores picks one, a master who looks
  at one store sees it and cannot change it, and a store's admin sees no field at all (`restricted`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCommerce.Store.StoreProfile

  @doc "The store picker's label."
  @spec label() :: String.t()
  def label, do: dgettext("mishka_gervaz", "Store")

  @doc """
  The stores the picker offers: the active sites that are a store, by name. A site Commerce was never set up
  on has no profile and is not offered. A field's `load`, called with the form's state for its actor.
  """
  @spec stores(Ash.Query.t(), map()) :: Ash.Query.t()
  def stores(query, state) do
    ids = store_ids(state)

    query
    |> Ash.Query.filter(active == true and id in ^ids)
    |> Ash.Query.sort(name: :asc, id: :asc)
  end

  defp store_ids(%{current_user: %{site_id: nil} = actor}) do
    StoreProfile
    |> Ash.Query.for_read(:master_read, %{}, actor: actor)
    |> Ash.Query.select([:site_id])
    |> Ash.read!()
    |> Enum.map(& &1.site_id)
  end

  defp store_ids(_no_master), do: []

  @doc """
  Whether the page handed the form its store, so the picker shows it and cannot change it. A master on All
  stores hands none (`site_id: nil`), and picks one in the form.
  """
  @spec handed?(map()) :: boolean()
  def handed?(%{defaults: %{site_id: site_id}}) when is_binary(site_id), do: true
  def handed?(_state), do: false
end
