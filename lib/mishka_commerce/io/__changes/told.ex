# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Changes.Told do
  @moduledoc """
  Tells the person who asked for a run that it ended, in the bell and under Activity, with a link to it, and tells telemetry
  (`[:mishka_cms, :commerce_io, :ended]`, with the list, the task, the state and the counts, and nothing of a row).
  """

  use Ash.Resource.Change
  use Gettext, backend: MishkaCmsCore.Gettext

  alias Ash.Changeset
  alias MishkaCmsCore.Notify
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Io.Run

  @type_name "commerce:io:ended"
  @page "/admin/dashboard/commerce/io/"

  @doc "The type of the notice."
  @spec type() :: String.t()
  def type, do: @type_name

  @impl true
  def change(changeset, _opts, _context) do
    changeset
    |> Changeset.force_change_attribute(:ended_at, DateTime.utc_now())
    |> Changeset.after_transaction(fn
      _changeset, {:ok, run} ->
        tell(run)
        {:ok, run}

      _changeset, failed ->
        failed
    end)
  end

  defp tell(%{id: id, site_id: site_id, asked_by_id: person} = run) do
    :telemetry.execute([:mishka_cms, :commerce_io, :ended], Map.take(run, Run.counts()), %{
      site_id: site_id,
      list: run.list,
      task: run.task,
      try?: run.try,
      state: run.state
    })

    {title, body, severity} = words(run)

    told =
      Notify.deliver(
        %{
          type: @type_name,
          title: title,
          body: body,
          severity: severity,
          link: @page <> id,
          source: "mishka_commerce"
        },
        site_id: site_id,
        user: person
      )

    with {:error, error} <- told,
         do: Failure.log("telling that a file is through", :error, error, [])
  end

  defp words(%{state: :failed}) do
    {gettext_noop("Your import or export stopped"),
     gettext_noop("Its page says why, and goes on from there."), :error}
  end

  defp words(%{task: :export}) do
    {gettext_noop("Your file is ready"),
     gettext_noop("Download it from its page. It is kept for a few days."), :success}
  end

  defp words(%{try: true}) do
    {gettext_noop("Your file was tried"),
     gettext_noop("Its page says what would change. Nothing was saved yet."), :success}
  end

  defp words(%{wrong: 0}),
    do: {gettext_noop("Your file is in"), gettext_noop("Every row went in."), :success}

  defp words(_some_wrong) do
    {gettext_noop("Your file is in, but for some rows"),
     gettext_noop("Its page names each row that needs a look."), :warning}
  end
end
