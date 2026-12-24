# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Io.RunCells do
  @moduledoc "The cells of the list of runs (`MishkaCommerce.Io.Run`), and the words of a run its page has too."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Io.Lists
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Shared.IoPage

  @doc "What it does, such as \"Import: Products\"."
  @spec title(map()) :: String.t()
  def title(%{task: task, list: list}), do: said(task, label(list))

  defp said(:export, list), do: gettext("Export: {$list}", list: list)
  defp said(:import, list), do: gettext("Import: {$list}", list: list)

  defp label(list) do
    case Lists.fetch(list) do
      {:ok, map} -> map.label()
      :error -> list
    end
  end

  @doc "The run with the way to its page, and its file."
  @spec what(map()) :: Phoenix.LiveView.Rendered.t()
  def what(run) do
    assigns = %{
      __changed__: nil,
      path: IoPage.path(run.id),
      title: title(run),
      file: run.file_name
    }

    ~H"""
    <span class="block min-w-0">
      <.link
        navigate={@path}
        class="block text-[12.5px] font-bold [overflow-wrap:anywhere] text-[#4f4bcc] no-underline"
      >
        {@title}
      </.link>
      <span
        :if={@file}
        class="block text-[11px] font-medium [overflow-wrap:anywhere] text-[#6f6d68]"
      >
        <bdi>{@file}</bdi>
      </span>
    </span>
    """
  end

  @doc "How it stands."
  @spec state(map()) :: Phoenix.LiveView.Rendered.t()
  def state(run) do
    assigns = %{__changed__: nil, pill: pill(run)}

    ~H"""
    <Components.pill entry={@pill} />
    """
  end

  @doc "The pill of its state."
  @spec pill(map()) :: map()
  def pill(%{state: :waiting}), do: Design.pill(:mute, gettext("Waiting"))
  def pill(%{state: :running}), do: Design.pill(:info, gettext("Runs now"))
  def pill(%{state: :stopped}), do: Design.pill(:warn, gettext("Stopped"))
  def pill(%{state: :failed}), do: Design.pill(:bad, gettext("Could not go on"))

  def pill(%{state: :done, wrong: wrong}) when wrong > 0,
    do: Design.pill(:warn, gettext("Needs a look"))

  def pill(%{state: :done, try: true}), do: Design.pill(:blue, gettext("Tried"))
  def pill(%{state: :done}), do: Design.pill(:ok, gettext("Done"))

  @doc "How many rows of how many."
  @spec rows(map()) :: Phoenix.LiveView.Rendered.t()
  def rows(run) do
    assigns = %{__changed__: nil, rows: count(run)}

    ~H"""
    <span class="text-[12.5px] font-medium text-[#3a382f]">{@rows}</span>
    """
  end

  @doc "How far it is, in rows."
  @spec count(map()) :: String.t()
  def count(%{task: :import, rows: rows, read: read, state: state})
      when state != :done and rows > 0,
      do:
        gettext("{$read} of {$rows}", read: Localized.number(read), rows: Localized.number(rows))

  def count(%{read: read}), do: Localized.number(read)

  @doc "When it was asked for."
  @spec asked(map()) :: Phoenix.LiveView.Rendered.t()
  def asked(run) do
    assigns = %{__changed__: nil, ago: Localized.ago(run.inserted_at)}

    ~H"""
    <span class="text-[12px] font-medium text-[#6f6d68]">{@ago}</span>
    """
  end

  @doc "The problems of the run `id`, for the table on its page."
  @spec of_run(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def of_run(query, id, _state) when is_binary(id), do: Ash.Query.filter(query, run_id == ^id)
  def of_run(query, _none, _state), do: Ash.Query.filter(query, false)

  @doc "The line of a problem."
  @spec line(map()) :: Phoenix.LiveView.Rendered.t()
  def line(problem) do
    assigns = %{__changed__: nil, line: Localized.number(problem.line)}

    ~H"""
    <span class="text-[12.5px] font-bold text-[#17161a]">{gettext("Row {$line}", line: @line)}</span>
    """
  end

  @doc "What is wrong, and in which column."
  @spec words(map()) :: Phoenix.LiveView.Rendered.t()
  def words(problem) do
    assigns = %{__changed__: nil, words: problem.words, column: problem.column}

    ~H"""
    <span class="block min-w-0 text-[12.5px] font-medium [overflow-wrap:anywhere] text-[#3a382f]">
      <b :if={@column}><bdi>{@column}</bdi>: </b>{@words}
    </span>
    """
  end
end
