# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.OrderDocument do
  @moduledoc """
  A paper of an order a plugin makes, such as an invoice or a customs form. It stands in "Documents" on the page of the order, beside the
  packing slip of the core.

      defmodule MyShop.GiftLetter do
        use MishkaCommerce.Plugin.OrderDocument,
          key: "my_shop.gift_letter",
          label: "Gift letter",
          summary: "A letter to put in the parcel.",
          icon: "gift"

        @impl true
        def of(%{id: id, test: false}, _site_id),
          do: [%{title: gettext("Gift letter"), note: gettext("To print"), path: "/admin/my_shop/letters/" <> id}]

        def of(_test_order, _site_id), do: []
      end

  `use MishkaCommerce.Test.OrderDocumentCase, plugin: MyShop.GiftLetter` proves one.

  `of/2` is asked each time the page is read, in a process of its own with a limit. It answers what is there already and makes
  nothing: a paper that takes a while is made by a job. It gets the facts of the order (`MishkaCommerce.Orders.Facts`), so no name and no
  address. A `path` is an address of this site, and the page behind it asks for its own permission. One that raises, is slow or answers
  another thing has no paper on the page, and the page says whose are missing.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.{Events, Failure, Plugin, PluginRun, Plugins}
  alias MishkaCommerce.Orders.Facts
  alias MishkaGervaz.Messages

  @limit 2_000

  guardedstruct using: {__MODULE__, :joins} do
    field :icon, String.t(), default: "doc", doc: "The icon beside its papers."

    callback :of, [order :: Facts.t(), site_id :: String.t()], [paper()],
      doc:
        "The papers of this order that are there, each with a `title`, a `path` and maybe a `note`."
  end

  defmodule Paper do
    @moduledoc "One paper of an order, as the page shows it."
    use GuardedStruct

    guardedstruct do
      field :title, String.t(), enforce: true, derives: "validate(string, not_empty, max_len=200)"
      field :note, String.t(), derives: "validate(optional=[string, max_len=200])"

      field :path, String.t(),
        enforce: true,
        derives: "validate(string, regex=^/[^/\\\\][^\\\\]*$, max_len=2000)"

      field :icon, String.t(), default: "doc"
    end
  end

  @type paper :: %{
          :title => String.t(),
          :path => String.t(),
          optional(:note) => String.t() | nil
        }

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.order_documents()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)

  @doc "The papers of `order` from every plugin that is on, and the names of the plugins that did not answer."
  @spec papers(Facts.t(), String.t(), pos_integer()) :: {[Paper.t()], [String.t()]}
  def papers(order, site_id, limit \\ @limit) do
    __MODULE__
    |> Plugins.all(site_id)
    |> Enum.map(&{&1.info(), asked(&1, order, site_id)})
    |> Enum.map(fn {info, task} -> {info, answer(task, limit, info)} end)
    |> Enum.reduce({[], []}, fn
      {_info, {:ok, papers}}, {all, silent} -> {all ++ papers, silent}
      {%{label: label}, :error}, {all, silent} -> {all, silent ++ [label]}
    end)
  end

  defp asked(plugin, order, site_id) do
    ask = Messages.in_caller_locale(fn -> Failure.guarded(plugin, :of, [order, site_id]) end)
    Task.Supervisor.async_nolink(PluginRun.supervisor(), ask)
  end

  defp answer(task, limit, info) do
    case Task.yield(task, limit) || Task.shutdown(task, :brutal_kill) do
      {:ok, {:ok, papers}} when is_list(papers) -> built(papers, info)
      _failed -> :error
    end
  end

  defp built(papers, %{icon: icon}) do
    built =
      Enum.map(papers, &if(is_map(&1), do: Paper.builder(Map.put(&1, :icon, icon)), else: :error))

    if Enum.all?(built, &match?({:ok, _paper}, &1)),
      do: {:ok, Enum.map(built, &elem(&1, 1))},
      else: :error
  end
end
