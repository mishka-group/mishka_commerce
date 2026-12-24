# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Shared.IoForm do
  @moduledoc """
  The one form every list opens to take rows out or bring rows in (#18), in a window:

      <button phx-click={IoForm.open("orders")}>...</button>

      <IoForm.window
        what="orders"
        title={gettext("Import and export orders")}
        current_user={@current_user}
        columns={[{gettext("Number"), "number"}, {gettext("Total"), "total"}]}
        counts={%{all: @all, shown: @shown, ticked: length(@ticked)}}
      />

  The page hears `{:form_saved, :create, %MishkaCommerce.Store.IoRequest{}}` and starts the run. It needs
  `MishkaCommerceWeb.Shared.FormWindow.attach/1`, as every form window does.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Store.IoRequest
  alias MishkaCommerceWeb.Shared.FormWindow

  @doc "What a button runs to open the form of the list `what`."
  def open(what), do: FormWindow.open(id(what))

  @doc "The id of the window of the list `what`."
  @spec id(String.t()) :: String.t()
  def id(what), do: "commerce-#{what}-io-form"

  attr(:what, :string, required: true, doc: "the list, such as `orders`")
  attr(:title, :string, required: true)
  attr(:current_user, :any, required: true)
  attr(:columns, :list, required: true, doc: "`{label, name}` of each column a file may have")

  attr(:counts, :map,
    required: true,
    doc: "`:all`, and `:shown` and `:ticked` where the list has them"
  )

  attr(:only, :atom,
    default: nil,
    values: [nil, :export],
    doc: "`:export` where no row is brought in"
  )

  attr(:rows, :atom,
    default: :all,
    values: [:all, :shown, :ticked],
    doc: "which rows are picked as it opens"
  )

  attr(:find_by, :list, default: [], doc: "`{label, name}` of what tells a row beside its id")

  attr(:formats, :list,
    default: [{"CSV", "csv"}],
    doc:
      "`{label, key}`, the built-in ones and those of plugins (`MishkaCommerce.Io.Formats.choices/1`)"
  )

  attr(:sources, :list, default: [], doc: "`{label, key}` of the plugins rows can come from")

  @doc "The window with the form."
  def window(assigns) do
    ~H"""
    <.live_component
      module={FormWindow}
      id={id(@what)}
      resource={IoRequest}
      current_user={@current_user}
      title={@title}
      sub={
        gettext(
          "A long run goes on in the background. Activity lists it, and you are told when it ends."
        )
      }
      icon="swap"
      width={640}
      save={gettext("Go on")}
      saving={gettext("Starting…")}
      defaults={
        %{
          what: @what,
          site_id: @current_user.site_id,
          only: @only,
          drafts?: @what == "products",
          source_choices: sources(@sources),
          rows: @rows,
          row_choices: rows(@counts),
          format_choices: @formats,
          column_choices: @columns,
          columns: Enum.map(@columns, &elem(&1, 1)),
          find_choices: [{gettext("Id"), "id"} | @find_by]
        }
      }
    />
    """
  end

  defp sources(plugins) do
    [{gettext("A file on this device"), "file"}, {gettext("A link to a file"), "link"} | plugins]
  end

  defp rows(%{all: nil, shown: nil, ticked: nil}), do: [{gettext("Everything"), "all"}]

  defp rows(%{all: nil} = counts),
    do: [{gettext("Everything"), "all"} | counts |> Map.put(:all, 0) |> rows() |> tl()]

  defp rows(counts) do
    for {key, value} <- [all: "all", shown: "shown", ticked: "ticked"],
        count = counts[key],
        key == :all or (count > 0 and count != counts[:all]) do
      {rows_label(key, Localized.number(count)), value}
    end
  end

  defp rows_label(:all, count), do: gettext("Everything, {$count}", count: count)
  defp rows_label(:shown, count), do: gettext("What the filters show, {$count}", count: count)
  defp rows_label(:ticked, count), do: gettext("The ticked rows, {$count}", count: count)
end
