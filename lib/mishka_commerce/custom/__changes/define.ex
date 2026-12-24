# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Custom.Changes.Define do
  @moduledoc """
  What a custom field must be before it is written (`does:` `:add` or `:save`): its kind is one the store has, its key is free in
  the whole store, a choice has at least two, it shows somewhere, and only a text and a choice are said in each language.

  A key that is left out is made from the name (`MishkaCommerce.Custom.Key`), with a number when another field has it. The fields
  of the store are held meanwhile, so two people at once never get one key or one place.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Custom.{Field, Fields, Key, Kinds, RecordType}

  @most 50
  @most_choice_letters 1_000

  @impl true
  def change(changeset, opts, _context) do
    changeset = changeset |> choices() |> places() |> languages()

    case opts[:does] do
      :add -> changeset |> kind() |> Changeset.before_action(&placed/1)
      :save -> changeset
    end
  end

  @doc "What a plugin is asked about, before it is saved: the field as it would be."
  @spec asked(Changeset.t(), term()) :: {:ok, map()} | {:error, Exception.t()}
  def asked(changeset, _actor) do
    with {:ok, field} <- Changeset.apply_attributes(changeset, force?: true),
         do: {:ok, %{field: field}}
  end

  defp site_id(changeset), do: changeset.tenant || Changeset.get_attribute(changeset, :site_id)

  defp kind(changeset) do
    kind = Changeset.get_attribute(changeset, :kind)
    site_id = site_id(changeset)

    if kind != "record" and is_binary(site_id) and Kinds.known?(kind, site_id),
      do: Changeset.force_change_attribute(changeset, :sorts_as, Kinds.sorts_as(kind, site_id)),
      else: wrong(changeset, :kind, dgettext_noop("errors", "is not a kind this store has"))
  end

  defp choices(changeset) do
    kind = Changeset.get_attribute(changeset, :kind)
    choices = Changeset.get_attribute(changeset, :choices) || []
    small = Enum.map(choices, &String.downcase/1)

    cond do
      kind != "choice" ->
        if choices == [],
          do: changeset,
          else: Changeset.force_change_attribute(changeset, :choices, [])

      Enum.count_until(choices, 2) < 2 ->
        wrong(changeset, :choices, dgettext_noop("errors", "needs at least two choices"))

      Enum.uniq(small) != small ->
        wrong(changeset, :choices, dgettext_noop("errors", "has a choice twice"))

      choices |> Enum.join() |> String.length() > @most_choice_letters ->
        wrong(changeset, :choices, dgettext_noop("errors", "has too many letters in all"))

      true ->
        changeset
    end
  end

  defp places(changeset) do
    case Changeset.get_attribute(changeset, :places) || [] do
      [] ->
        wrong(changeset, :places, dgettext_noop("errors", "needs at least one place"))

      given ->
        in_order = Enum.filter(Field.places(), &(&1 in given))
        Changeset.force_change_attribute(changeset, :places, in_order)
    end
  end

  defp languages(changeset) do
    if Kinds.translated?(Changeset.get_attribute(changeset, :kind)),
      do: changeset,
      else: Changeset.force_change_attribute(changeset, :translated, false)
  end

  defp placed(%{valid?: false} = changeset), do: changeset

  defp placed(changeset) do
    site_id = site_id(changeset)

    Fields.alone(site_id, fn ->
      fields = Field |> Ash.Query.sort(position: :asc) |> read(site_id)
      types = read(RecordType, site_id)
      record = Changeset.get_attribute(changeset, :record)
      beside = Enum.filter(fields, &(&1.record == record))

      if Enum.count(beside, &is_nil(&1.archived_at)) >= @most,
        do:
          wrong(
            changeset,
            :record,
            dgettext_noop("errors", "has 50 fields, and that is the most")
          ),
        else:
          changeset
          |> Changeset.force_change_attribute(:position, last(beside))
          |> key(Enum.map(fields ++ types, &{&1.key, &1}))
    end)
  end

  defp read(of, site_id), do: Ash.read!(of, tenant: site_id, authorize?: false)

  defp last([]), do: 0
  defp last(fields), do: fields |> Enum.map(& &1.position) |> Enum.max() |> Kernel.+(1)

  defp key(changeset, taken) do
    case Changeset.get_attribute(changeset, :key) do
      typed when typed in [nil, ""] ->
        made = changeset |> Changeset.get_attribute(:name) |> Key.from(length(taken) + 1)
        Changeset.force_change_attribute(changeset, :key, free(made, taken))

      typed ->
        typed(changeset, typed, Key.problem(typed), List.keyfind(taken, typed, 0))
    end
  end

  defp typed(changeset, _key, nil, nil), do: changeset

  defp typed(changeset, key, nil, {_key, %{name: name}}) do
    message =
      dgettext("errors", "is used by {$name}. Write another one, such as {$key}",
        name: name,
        key: key <> "_2"
      )

    wrong(changeset, :key, message)
  end

  defp typed(changeset, _key, problem, _taken), do: wrong(changeset, :key, problem)

  @doc "`key`, or with the first number that is free among `taken`, `[{key, whose}]`."
  @spec free(String.t(), [{String.t(), term()}]) :: String.t()
  def free(key, taken) do
    [key]
    |> Stream.concat(Stream.map(Stream.iterate(2, &(&1 + 1)), &"#{key}_#{&1}"))
    |> Enum.find(&(not List.keymember?(taken, &1, 0)))
  end

  defp wrong(changeset, field, message),
    do: Changeset.add_error(changeset, field: field, message: message)
end
