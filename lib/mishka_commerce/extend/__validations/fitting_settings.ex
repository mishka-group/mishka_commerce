# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Validations.FittingSettings do
  @moduledoc """
  The settings of a plugin fit the struct the plugin named, whoever saves them: a form, a script or an API. A plugin without
  settings, or one that is not there, keeps none. No message holds what was typed.

  A secret that is not in the values stays as the row has it, so it counts as there.
  """

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Extend.PluginSettings
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Helpers.Secret

  @impl true
  def validate(changeset, _opts, _context) do
    values = Changeset.get_attribute(changeset, :values) || %{}

    case PluginSettings.struct_of(changeset) do
      nil ->
        {:error, field: :plugin, message: dgettext("errors", "This plugin has no settings.")}

      struct ->
        fits(
          struct,
          Map.new(values, fn {key, value} -> {to_string(key), value} end),
          kept(changeset, struct)
        )
    end
  end

  defp kept(%{data: %{values: %{} = values} = row}, struct) do
    for name <- Secret.names(struct),
        {:ok, text} <- [Secret.open(values[name], Secret.place(row, :values, name))],
        into: %{},
        do: {name, text}
  end

  defp kept(_new, _struct), do: %{}

  defp fits(struct, values, kept) do
    fields = Enum.map(struct.__fields__(), &to_string(&1.name))
    typed = for {name, value} <- values, value != "", into: %{}, do: {name, plain(value)}
    asked = kept |> Map.merge(typed) |> Map.reject(fn {_name, value} -> is_nil(value) end)

    with [] <- Map.keys(values) -- fields,
         {:ok, {:ok, _settings}} <- Failure.guarded(struct, :builder, [asked]) do
      :ok
    else
      _refused ->
        {:error, field: :values, message: dgettext("errors", "A setting needs another look.")}
    end
  end

  defp plain(%Secret{} = secret), do: Secret.reveal(secret)
  defp plain(value), do: value
end
