# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Pictures do
  @moduledoc """
  A picture or a file in a cell is its whole address, `https://shop.example/media/mug.webp`, so another store can take it from there.

  One of the store's own library is found by its path. Any other is downloaded by the core as the person who runs the import: only from
  a public `https` address, up to 10 MB, checked as an upload is (`MishkaCmsCore.Runtime.SafeFetch`). A try downloads nothing. The same
  address is fetched once a run.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Runtime
  alias MishkaCmsCore.Runtime.Media
  alias MishkaCommerce.Io.Mapping
  alias MishkaCommerce.Storefront.Address

  @doc "The address of a file of the store, by its path in the library."
  @spec address(String.t() | nil, String.t()) :: String.t() | nil
  def address(nil, _site_id), do: nil
  def address("http" <> _whole = address, _site_id), do: address

  def address(path, site_id),
    do: (Address.base(site_id) || "") <> "/" <> String.trim_leading(path, "/")

  @doc "The id of the file at `address` in the library of the store, `{:ok, nil}` for one that a try would download."
  @spec id(String.t(), Mapping.scope()) :: {:ok, String.t() | nil} | {:error, String.t()}
  def id(address, scope),
    do: Mapping.once(scope, {:file, address}, fn -> look_up(address, scope) end)

  defp look_up(address, %{site_id: site_id, try?: try?} = scope) do
    case own(address, site_id) do
      %{id: id} -> {:ok, id}
      nil -> brought(URI.parse(address), address, try?, scope)
    end
  end

  defp own(address, site_id) do
    base = Address.base(site_id) || ""

    path =
      case address do
        ^base <> path when base != "" -> path
        "/" <> _path -> address
        _elsewhere -> nil
      end

    if path do
      plain = path |> URI.decode() |> String.trim_leading("/")

      Media
      |> Ash.Query.for_read(:read, %{}, Mapping.system(%{site_id: site_id}))
      |> Ash.Query.filter(relative_path in ^[plain, "/" <> plain])
      |> Ash.Query.select([:id])
      |> Ash.Query.limit(1)
      |> Ash.read_one!()
    end
  end

  defp brought(%URI{scheme: "https", host: "" <> _host}, _address, true, _scope), do: {:ok, nil}

  defp brought(%URI{scheme: "https", host: "" <> _host}, address, false, %{opts: opts}) do
    case Runtime.upload_media_from_url(address, opts) do
      {:ok, %{id: id}} ->
        {:ok, id}

      {:error, %Ash.Error.Forbidden{}} ->
        {:error, gettext("You may not add files to the media library, so none is fetched.")}

      {:error, _why} ->
        {:error,
         gettext(
           "The file at {$address} could not be fetched. Open the address in a browser: anybody must be able to see it.",
           address: String.slice(address, 0, 120)
         )}
    end
  end

  defp brought(_no_address, address, _try?, _scope) do
    {:error,
     gettext(
       "“{$address}” is not the address of a file. It starts with https://, or is one of the media library.",
       address: String.slice(address, 0, 120)
     )}
  end
end
