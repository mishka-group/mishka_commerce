# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Live.Admin.Dashboard.IoRun.Index do
  @moduledoc """
  One import or export, `/admin/dashboard/commerce/io/<id>` (#18): how far it is while it runs, what became of the rows, each row that
  needs a look with its line and a sentence, and what can be done next: stop it, go on, bring the tried file in for real, or download
  the file of an export.

  The page reads the run again as its broadcasts come. The link of the file is made anew each time and lasts ten minutes
  (`MishkaCommerceWeb.IoFileController`), so the button asks for one as it is pressed.
  """

  use MishkaCmsCore.ExtensionLiveView

  on_mount(
    {MishkaCmsCore.LiveUserAuth,
     {:require_permission, MishkaCommerceWeb.SidebarMenu.permissions("commerce.io")}}
  )

  on_mount(MishkaCmsCore.Accounts.AdminSite)

  require Ash.Query

  alias MishkaCmsCore.ErrorsExceptions.NotFoundError
  alias MishkaCmsCore.Localized
  alias MishkaCmsCoreWeb.Live.Admin.LivePage
  alias MishkaCommerce.Helpers.{Reader, TimeZones}
  alias MishkaCommerce.Io.{Problem, Run}
  alias MishkaCommerceWeb.{Components, IoFileController, UIAdapter}
  alias MishkaCommerceWeb.Parts.Io.RunCells
  alias MishkaCommerceWeb.Shared.{IoPage, LiveSwitch, Refusal, StoreName}
  alias MishkaGervaz.Table.Web.Live
  alias MishkaGervaz.Toast

  @problems "commerce-io-problems"

  @impl true
  def mount(%{"id" => id}, _session, %{assigns: %{current_user: user}} = socket) do
    case read(id, user) do
      nil ->
        raise NotFoundError, message: "Run not found"

      run ->
        new_socket =
          socket
          |> assign(
            page_title: RunCells.title(run),
            run: run,
            store: is_nil(user.site_id) && StoreName.of(run.site_id),
            problems: @problems,
            resource: Problem
          )
          |> Toast.attach()
          |> LiveSwitch.tables("io", &again/1)

        {:ok, new_socket}
    end
  end

  defp read(id, %{site_id: site_id} = user) do
    with {:ok, id} <- Ecto.UUID.cast(id),
         {:ok, run} <-
           Run
           |> Ash.Query.for_read(
             Reader.action(site_id, :read, :master_read),
             %{},
             Reader.opts(user)
           )
           |> Ash.Query.filter(id == ^id)
           |> Ash.Query.load(:has_file)
           |> Ash.read_one() do
      run
    else
      _none -> nil
    end
  end

  defp again(%{assigns: %{run: before, current_user: user}} = socket) do
    case read(before.id, user) do
      nil ->
        push_navigate(socket, to: IoPage.path())

      run ->
        if run.wrong != before.wrong, do: send_update(Live, id: @problems, gervaz_refresh: true)
        assign(socket, :run, run)
    end
  end

  @impl true
  def handle_params(_params, _uri, socket), do: {:noreply, socket}

  @impl true
  def handle_event("stop", _params, socket),
    do: {:noreply, act(socket, &MishkaCommerce.stop_run/3)}

  def handle_event("go_on", _params, socket),
    do: {:noreply, act(socket, &MishkaCommerce.go_on_with_run/3)}

  def handle_event("for_real", _params, socket),
    do: {:noreply, act(socket, &MishkaCommerce.run_for_real/3)}

  def handle_event("download", _params, %{assigns: %{run: run, current_user: user}} = socket),
    do: {:noreply, redirect(socket, to: path(socket, IoFileController.path(socket, run, user)))}

  def handle_event(_event, _params, socket), do: {:noreply, socket}

  defp act(%{assigns: %{run: run, current_user: user}} = socket, action) do
    case action.(run, %{}, Reader.acting(user, run.site_id)) do
      {:ok, _run} -> again(socket)
      {:error, error} -> socket |> again() |> Toast.push(:bad, Refusal.sentence(error, Run))
    end
  end

  @impl true
  def handle_info(
        {:commerce, "io", _moment, %{id: id}} = message,
        %{assigns: %{run: %{id: id}}} = socket
      ),
      do: {:noreply, LivePage.heard_row(socket, message, %{}, &again/1)}

  def handle_info(_another, socket), do: {:noreply, socket}

  ## The words of the page

  defp live?(%{state: state}), do: state in [:waiting, :running]

  defp progress(%{state: :waiting, read: 0}), do: gettext("It starts in a moment.")

  defp progress(%{task: :import, rows: 0}), do: gettext("The file is being read.")

  defp progress(%{task: :import} = run),
    do: gettext("Row {$rows}. You can leave this page, it goes on.", rows: RunCells.count(run))

  defp progress(%{read: read}) do
    gettext(
      ".input {$count :number}\n.match $count\none {{{$count} row is in the file. You can leave this page, it goes on.}}\n* {{{$count} rows are in the file. You can leave this page, it goes on.}}",
      count: read
    )
  end

  defp outcome(%{state: :failed, why: why}),
    do: {:bad, "warn", gettext("It could not go on"), why || gettext("Try it again.")}

  defp outcome(%{state: :stopped}) do
    {:warn, "pause", gettext("You stopped it"),
     gettext("What was done stays. It goes on from the same row, and no row is done twice.")}
  end

  defp outcome(%{task: :export} = run) do
    {:ok, "check", gettext("Your file is ready"),
     gettext("It is deleted on {$day}.", day: day(run))}
  end

  defp outcome(%{try: true}) do
    {:info, "beaker", gettext("A try only, nothing is saved"),
     gettext("This is what would happen. When it looks right, bring the file in for real.")}
  end

  defp outcome(%{wrong: 0}),
    do: {:ok, "check", gettext("Your file is in"), gettext("Every row went in.")}

  defp outcome(_some_wrong) do
    {:warn, "warn", gettext("Your file is in, but for some rows"),
     gettext(
       "Correct those rows in your file and bring it in again. The rest is found and left as it is."
     )}
  end

  defp day(%{keep_until: at, site_id: site_id}),
    do:
      at |> DateTime.shift_zone!(TimeZones.of(site_id)) |> DateTime.to_date() |> Localized.date()

  defp tiles(%{task: :export} = run) do
    [
      tile(gettext("Rows"), run.read, "list", :info, "rows"),
      %{
        label: gettext("Size"),
        value: size(run.bytes),
        icon: "box",
        tone: :mute,
        testid: "commerce-io-tile-size"
      }
    ]
  end

  defp tiles(run) do
    [
      tile(gettext("Rows read"), run.read, "list", :info, "read"),
      tile(
        if(run.try, do: gettext("To add"), else: gettext("Added")),
        run.added,
        "plus",
        :ok,
        "added"
      ),
      tile(
        if(run.try, do: gettext("To change"), else: gettext("Changed")),
        run.updated,
        "edit",
        :blue,
        "updated"
      ),
      tile(gettext("As they were"), run.same + run.left, "check", :mute, "same"),
      tile(
        gettext("Need a look"),
        run.wrong,
        "warn",
        if(run.wrong > 0, do: :warn, else: :mute),
        "wrong"
      )
    ]
  end

  defp tile(label, count, icon, tone, name) do
    %{
      label: label,
      value: Localized.number(count),
      icon: icon,
      tone: tone,
      testid: "commerce-io-tile-" <> name
    }
  end

  defp size(bytes) when bytes < 1_000_000,
    do: gettext("{$size} KB", size: Localized.number(div(bytes + 999, 1_000)))

  defp size(bytes),
    do: gettext("{$size} MB", size: Localized.number(Float.round(bytes / 1_000_000, 1)))
end
