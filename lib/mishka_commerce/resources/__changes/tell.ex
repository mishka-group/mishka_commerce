# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.Tell do
  @moduledoc """
  Tells the plugins what an action did (`MishkaCommerce.PluginRun.tell/3`), once it is committed:

      change {Tell, notice: Events.product_created(), payload: :product}

    * `notice:` is one of `MishkaCommerce.Events.notices/0`;
    * `payload:` is the name the record has in the payload, or a function of the record that answers the payload.

  An action that tells more than one thing, or not every time, gives `news:` instead, a function of the record that
  answers `[{notice, payload}]`. It runs after the commit, so it reads what is stored:

      change {Tell, news: &MishkaCommerce.Catalogue.SetPrice.news/1}

  The change hands Ash a notification for this module, which is its notifier too. Ash keeps it until the
  outermost transaction is through, so an action that runs inside another tells nothing when the whole is rolled
  back. Give it last in the action: it takes the record as the changes before it left it.

  What an action does as a step of a rule (`MishkaCommerce.Custom.Steps.context/1`) is told with `by_rule`, the id of the run, so no
  rule hears what a rule did.
  """

  use Ash.Resource.Change
  use Ash.Notifier

  alias Ash.Changeset
  alias Ash.Notifier.Notification
  alias MishkaCommerce.{Events, PluginRun}

  @notices Events.notices()

  @impl Ash.Resource.Change
  def init(opts) do
    if is_function(opts[:news], 1) or (opts[:notice] in @notices and opts[:payload] != nil),
      do: {:ok, opts},
      else:
        {:error, "Tell needs a :notice of MishkaCommerce.Events with its :payload, or its :news"}
  end

  @impl Ash.Resource.Change
  def change(%{resource: resource} = changeset, opts, %{source_context: source}) do
    by_rule = get_in(source, [:shared, :commerce_rule])

    Changeset.after_action(changeset, fn _changeset, record ->
      notification =
        Notification.new(resource,
          data: record,
          for: __MODULE__,
          metadata: %{told: opts, by_rule: by_rule}
        )

      {:ok, record, [notification]}
    end)
  end

  @impl Ash.Notifier
  def notify(%Notification{data: %{site_id: site_id} = record, metadata: %{told: opts} = about}) do
    for {notice, payload} <- news(opts[:news], opts, record),
        do: PluginRun.tell(notice, by(payload, about[:by_rule]), site_id)

    :ok
  end

  defp by(payload, nil), do: payload
  defp by(payload, run_id), do: Map.put(payload, :by_rule, run_id)

  defp news(nil, opts, record), do: [{opts[:notice], payload(opts[:payload], record)}]
  defp news(news, _opts, record), do: news.(record)

  defp payload(name, record) when is_atom(name), do: %{name => record}
  defp payload(read, record), do: read.(record)
end
