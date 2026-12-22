# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers.Changes.TagMany do
  @moduledoc """
  Adds the tag of a `MishkaCommerce.Buyers.TagForm` to its customers, in one transaction, as the person who
  sent it. The customers who have it already are not touched.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCommerce.Buyers.{Customer, Helpers}

  @impl true
  def create(changeset, _opts, %{actor: actor, tenant: tenant}) do
    %{tag: tag, customer_ids: ids} = changeset.attributes
    tag = Helpers.tag(tag)
    opts = [actor: actor, tenant: tenant]

    with {:ok, customers} <- customers(ids, tenant, opts),
         new = Enum.reject(customers, &has?(&1, tag)),
         :ok <- some(customers, new),
         {:ok, tagged} <- add(new, tag, opts) do
      form = struct(changeset.resource, id: Ash.UUID.generate(), tag: tag, customer_ids: ids)
      {:ok, %{form | tagged_ids: tagged}}
    end
  end

  # A master on All stores has no store of their own, so the customers say whose they are.
  defp customers(ids, nil, opts), do: read(:master_list, ids, opts)
  defp customers(ids, _store, opts), do: read(:list, ids, opts)

  defp read(action, ids, opts) do
    Customer
    |> Ash.Query.for_read(action, %{}, opts)
    |> Ash.Query.filter(id in ^ids and not is_erased)
    |> Ash.read()
  end

  defp has?(%{tags: tags}, tag), do: Enum.any?(tags, &Helpers.same_tag?(&1, tag))

  defp some([_one], []), do: refuse(dgettext_noop("errors", "is on this customer already"))
  defp some(_customers, []), do: refuse(dgettext_noop("errors", "is on all of them already"))
  defp some(_customers, _new), do: :ok

  defp refuse(message), do: {:error, InvalidAttribute.exception(field: :tag, message: message)}

  defp add(customers, tag, opts) do
    Ash.transact(Customer, fn ->
      customers |> Enum.sort_by(& &1.id) |> Enum.reduce_while([], &tagged(&1, &2, tag, opts))
    end)
  end

  defp tagged(%{site_id: site_id} = customer, done, tag, opts) do
    case MishkaCommerce.tag_customer(customer, tag, Keyword.put(opts, :tenant, site_id)) do
      {:ok, %{id: id}} -> {:cont, [id | done]}
      {:error, error} -> {:halt, {:error, error}}
    end
  end
end
