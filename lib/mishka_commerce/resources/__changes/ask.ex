# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Changes.Ask do
  @moduledoc """
  Asks the store's plugins before an action does its work (`MishkaCommerce.PluginRun.ask/4`):

      change {Ask, question: Events.product_before_delete(), payload: :product, on: :status}

    * `question:` is one of `MishkaCommerce.Events.questions/0`;
    * `payload:` is the name the record has in the payload, or a function of the changeset and the actor that
      answers `{:ok, payload}`, or `{:error, error}` to refuse with nobody asked;
    * `on:` is the field the refusal stands at.

  A refusal, and a plugin that fails, stops the action with the plugin's sentence. It asks before the transaction
  opens, since a plugin has a connection of its own, and not at all when the action is refused already.

  Nothing of the answer is read here. Code that reads what a plugin changed calls `PluginRun` itself.

  ## Once for many

  Code that runs one action for many records in one transaction asks about all of them first, with `ask/4`, and
  gives each action the context it answers, so none asks again:

      with {:ok, context} <- Ask.ask(Events.stock_before_move(), %{move: all}, site_id, :units),
           do: MishkaCommerce.change_stock(shelf, params, context: context, ...)
  """

  use Ash.Resource.Change

  alias Ash.Changeset
  alias Ash.Error.Changes.InvalidChanges
  alias MishkaCommerce.{Events, PluginRun}

  @questions Events.questions()

  @impl true
  def init(opts) do
    if opts[:question] in @questions and opts[:payload] != nil and opts[:on] != nil,
      do: {:ok, opts},
      else:
        {:error,
         "Ask needs a :question of MishkaCommerce.Events, a :payload and the field it is :on"}
  end

  @impl true
  def change(%{context: context} = changeset, opts, %{actor: actor}) do
    if context[:commerce_asked] == opts[:question],
      do: changeset,
      else: Changeset.before_transaction(changeset, &asked(&1, opts, actor))
  end

  defp asked(changeset, opts, actor) do
    with {:ok, payload} <- payload(opts[:payload], changeset, actor),
         {:ok, _context} <- ask(opts[:question], payload, site_id(changeset), opts[:on]) do
      changeset
    else
      {:error, error} -> Changeset.add_error(changeset, error)
    end
  end

  @doc """
  The context of an action that tells what happened already, such as money that came, so nobody can refuse it and nobody is
  asked: `told(Events.order_before_step())`.
  """
  @spec told(String.t()) :: map()
  def told(question) when question in @questions, do: %{commerce_asked: question}

  @doc "Asks about `payload` in the store `site_id`: the context of the actions that follow, or the refusal on `field`."
  @spec ask(String.t(), map(), String.t(), atom()) :: {:ok, map()} | {:error, Exception.t()}
  def ask(question, payload, site_id, field) do
    case PluginRun.ask(question, payload, site_id) do
      {:ok, _payload} ->
        {:ok, told(question)}

      {:refuse, sentence} ->
        {:error, InvalidChanges.exception(fields: [field], message: sentence)}
    end
  end

  defp payload(name, %{data: record}, _actor) when is_atom(name), do: {:ok, %{name => record}}
  defp payload(read, changeset, actor), do: read.(changeset, actor)

  defp site_id(%{data: %{site_id: site_id}}) when is_binary(site_id), do: site_id
  defp site_id(%{tenant: site_id}), do: site_id
end
