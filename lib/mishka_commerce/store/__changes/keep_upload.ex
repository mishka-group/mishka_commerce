# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Store.Changes.KeepUpload do
  @moduledoc """
  Keeps the file of an import that is asked for (`MishkaCommerce.Store.IoRequest`): the form deletes what was uploaded once it is
  saved, so the file is copied to one that lives as long as the page. A file with no name Commerce can read is refused in the form.
  Of a long name the end is kept, as that says what the file is.
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCommerce.Io.Formats

  @impl true
  def change(changeset, _opts, _context) do
    if Changeset.get_attribute(changeset, :task) == :import and
         Changeset.get_attribute(changeset, :source) == "file",
       do: Changeset.before_action(changeset, &keep/1),
       else: changeset
  end

  defp keep(changeset) do
    site_id = Changeset.get_attribute(changeset, :site_id)

    with [%{} = file | _none] <- Changeset.get_argument(changeset, :files),
         name = file |> at(:client_name) |> to_string() |> ending(),
         {:ok, _format} <- Formats.of_file(name, site_id) do
      {:ok, path} = Plug.Upload.random_file("commerce_io")
      File.cp!(at(file, :path), path)
      Changeset.force_change_attributes(changeset, %{path: path, file_name: name})
    else
      :error ->
        Changeset.add_error(changeset, field: :files, message: Formats.unknown(site_id))

      _no_file ->
        Changeset.add_error(changeset, field: :files, message: dgettext("errors", "is required"))
    end
  end

  defp ending(name), do: name |> String.graphemes() |> Enum.take(-200) |> Enum.join()

  defp at(file, key), do: file[key] || file[to_string(key)]
end
