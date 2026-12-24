# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Files do
  @moduledoc """
  The file of a run (`MishkaCommerce.Io.Run`): kept in the database in parts of a megabyte, packed, so it is there for whichever server
  takes the run up, and is never held whole.

  A finished file is handed over behind a link that lasts ten minutes and works for the person who asked for it alone
  (`MishkaCommerceWeb.IoFileController`). It is deleted with its run after the days of the setting `commerce.io.keep_days`.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.SafeFetch
  alias MishkaCommerce.Io.FilePart
  alias MishkaCommerce.Settings

  @piece 1_000_000
  @most_bytes 50_000_000
  @lasts 600
  @salt "commerce io file"

  @doc "The most bytes a file that is brought in may have."
  @spec most_bytes() :: pos_integer()
  def most_bytes, do: @most_bytes

  @doc "How many days a run and its file are kept."
  @spec keep_days(String.t()) :: pos_integer()
  def keep_days(site_id), do: Settings.get("commerce.io.keep_days", site_id)

  @doc "Keeps the file at `path` as the one the run reads, and answers its size."
  # sobelow_skip ["Traversal.FileModule"]
  @spec take(struct(), Path.t()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def take(run, path), do: keep(run, File.stream!(path, @piece))

  @doc "Keeps what is at the `address` as the file the run reads. Only a public address is asked (`SafeFetch`)."
  # sobelow_skip ["Traversal.FileModule"]
  @spec bring(struct(), String.t()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def bring(run, address) do
    with {:ok, path} <- SafeFetch.download(address, max_bytes: @most_bytes, timeout: 60_000) do
      kept = take(run, path)
      File.rm(path)
      kept
    end
  end

  @doc "Keeps the `pieces` of a text as the file the run reads, in place of one that is there."
  @spec keep(struct(), Enumerable.t()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def keep(run, pieces) do
    Ash.transact(FilePart, fn ->
      drop(run, :in)

      pieces
      |> Stream.transform(
        fn -> "" end,
        &even(&1, &2),
        fn rest -> {if(rest == "", do: [], else: [rest]), ""} end,
        fn _rest -> :ok end
      )
      |> Stream.with_index()
      |> Enum.reduce_while(0, &counted(run, &1, &2))
      |> sized()
    end)
    |> case do
      {:ok, {:refused, sentence}} -> {:error, sentence}
      kept -> kept
    end
  end

  defp counted(_run, {piece, _place}, bytes) when bytes + byte_size(piece) > @most_bytes,
    do: {:halt, :too_large}

  defp counted(run, {piece, place}, bytes) do
    write(run, :in, place, piece)
    {:cont, bytes + byte_size(piece)}
  end

  defp even(piece, held) do
    case held <> IO.iodata_to_binary(piece) do
      text when byte_size(text) < @piece -> {[], text}
      text -> {[text], ""}
    end
  end

  defp sized(0), do: {:refused, dgettext("errors", "is empty")}

  defp sized(:too_large) do
    {:refused,
     dgettext(
       "errors",
       "is larger than {$size} MB. Split it and bring the parts in one after the other",
       size: Localized.number(div(@most_bytes, 1_000_000))
     )}
  end

  defp sized(bytes), do: bytes

  @doc "Writes one part of a file."
  @spec write(struct(), :in | :out, non_neg_integer(), iodata()) :: :ok
  def write(%{id: id, site_id: site_id}, of, place, text) do
    FilePart
    |> Ash.Changeset.for_create(
      :system_write,
      %{run_id: id, of: of, place: place, body: :zlib.gzip(text)},
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create!()

    :ok
  end

  @doc "The file of the run as a stream of its parts, each read as it is asked for."
  # sobelow_skip ["DOS.Decompression"]
  @spec stream(struct(), :in | :out) :: Enumerable.t()
  def stream(%{id: id, site_id: site_id}, of) do
    Stream.unfold(0, fn place ->
      FilePart
      |> Ash.Query.filter(run_id == ^id and of == ^of and place == ^place)
      |> Ash.read_one!(tenant: site_id, authorize?: false)
      |> case do
        nil -> nil
        %{body: body} -> {:zlib.gunzip(body), place + 1}
      end
    end)
  end

  @doc "Takes the parts of a file away."
  @spec drop(struct(), :in | :out) :: :ok
  def drop(%{id: id, site_id: site_id}, of) do
    FilePart
    |> Ash.Query.filter(run_id == ^id and of == ^of)
    |> Ash.bulk_destroy!(:system_drop, %{}, tenant: site_id, authorize?: false)

    :ok
  end

  @doc "The key of the link to the file of `run`, for `person` and for ten minutes."
  @spec sign(Phoenix.LiveView.Socket.t(), struct(), map()) :: String.t()
  def sign(socket, %{id: id}, %{id: person}), do: Phoenix.Token.sign(socket, @salt, {id, person})

  @doc "The id of the run a key opens for `person`, or `:error` for another person, another key or an old one."
  @spec opened(Plug.Conn.t(), String.t(), map()) :: {:ok, String.t()} | :error
  def opened(conn, key, %{id: person}) do
    case Phoenix.Token.verify(conn, @salt, key, max_age: @lasts) do
      {:ok, {id, ^person}} -> {:ok, id}
      _another -> :error
    end
  end
end
