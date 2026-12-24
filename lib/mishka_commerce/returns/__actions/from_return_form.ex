# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Returns.Actions.FromReturnForm do
  @moduledoc """
  What the forms of returns do, as the person who sent them, in the store the page named:

  | `does:` | The form |
  |---|---|
  | `:ask` | `MishkaCommerce.Returns.AskForm`: writes down what a buyer asks for |
  | `:way` | `MishkaCommerce.Returns.WayForm`: the postage and the label of a return |
  | `:reason` | `MishkaCommerce.Returns.ReasonForm`: a reason of the store, or other words for one of a plugin |
  | `:rules` | `MishkaCommerce.Returns.RulesForm`: the settings of the store, with what was there `before` |

  A refusal of the return is said on the field it is about.
  """

  use Ash.Resource.ManualCreate
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Helpers.{FormRefusal, Reader}
  alias MishkaCommerce.Returns.{Rules, RulesForm}
  alias MishkaCommerce.Settings

  @fields %{
    ask:
      {%{pieces: :units, reason: :reason, wants: :wants, way_back: :way, words: :words}, :units},
    way: {%{postage: :postage, label_url: :label_url}, :postage},
    reason: {%{label: :label, icon: :icon, colour: :colour}, :label},
    rules: {%{}, :days}
  }

  @impl true
  def create(changeset, opts, %{actor: actor}) do
    form = struct(changeset.resource, Map.put(changeset.attributes, :id, Ash.UUID.generate()))
    {fields, other} = @fields[opts[:does]]

    case done(opts[:does], form, Reader.acting(actor, form.store)) do
      {:ok, said} -> {:ok, Map.merge(form, said)}
      {:error, error} -> {:error, FormRefusal.of(error, fields, other)}
    end
  end

  defp done(:ask, form, scope) do
    pieces =
      for {id, units} <- form.units || %{},
          is_integer(units) and units > 0,
          do: %{line_id: id, quantity: units}

    facts = %{reason: form.reason, wants: form.wants, way_back: form.way, words: form.words}

    if pieces == [] do
      {:error, gettext("Say how many come back.")}
    else
      with {:ok, return} <- MishkaCommerce.ask_return(form.about, pieces, facts, scope),
           do: {:ok, %{made_id: return.id}}
    end
  end

  defp done(:way, form, scope) do
    facts = Map.take(form, [:postage, :label_url])

    with {:ok, return} <- MishkaCommerce.get_return(form.about, scope),
         {:ok, return} <- MishkaCommerce.choose_return(return, facts, scope),
         do: {:ok, %{made_id: return.id}}
  end

  defp done(:reason, %{about: key} = form, scope) do
    facts = Map.take(form, [:label, :icon, :colour, :faulty, :hidden])

    answer =
      if key,
        do: MishkaCommerce.say_return_reason(key, facts, scope),
        else: facts |> Map.delete(:hidden) |> MishkaCommerce.add_return_reason(scope)

    with {:ok, row} <- answer, do: {:ok, %{made_id: row.id}}
  end

  defp done(:rules, form, scope) do
    now = RulesForm.now(form.store)

    wanted =
      Map.new(now, fn {name, was} ->
        {name, Map.get(form, name) || (is_boolean(was) && false) || 0}
      end)

    with :ok <- put(scope[:actor], form.store, wanted),
         do: {:ok, %{before: if(wanted != now, do: now)}}
  end

  @doc "Sets the rules of the store that are not so already, as `actor`."
  @spec put(map(), String.t(), map()) :: :ok | {:error, term()}
  def put(actor, site_id, rules) do
    now = RulesForm.now(site_id)

    Enum.find_value(rules, :ok, fn {name, value} ->
      with true <- now[name] != value,
           {:error, error} <- Settings.put(actor, Rules.key(name), value, site_id) do
        {:error, error}
      else
        _set_or_so_already -> nil
      end
    end)
  end
end
