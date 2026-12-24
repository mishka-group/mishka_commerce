# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Running do
  @moduledoc """
  Does a run (`MishkaCommerce.Io.Run`), from wherever it is. The job takes the run for itself, finds the person who asked for it with
  the permissions they have now, and hands it to `MishkaCommerce.Io.Exporting` or `MishkaCommerce.Io.Importing`.

  Those write through `through/3`: the run is locked, and unless this job still has it and nobody stopped it, nothing is written. So
  the record, its counts and the place in the file change together or not at all.

  An action that asks a plugin before its own transaction asks inside this one, which Ash warns of for each row: that is meant, and
  a plugin has a time limit (`MishkaCommerce.PluginRun`).
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Failure
  alias MishkaCommerce.Helpers.Reader
  alias MishkaCommerce.Io.{Ended, Exporting, Importing, Lists, Run}

  @inside %{shared: %{warn_on_transaction_hooks?: false}}

  @doc "Does the run, if no other job has it. What it could not do is in the run; only what broke raises, and is tried again."
  @spec go(struct()) :: :ok
  def go(run) do
    case take(run) do
      {:ok, run} -> run |> done() |> ended()
      :taken -> :ok
    end
  end

  defp take(%{id: id, site_id: site_id}) do
    claim = Ash.UUID.generate()

    {:ok, answer} =
      Ash.transact(Run, fn ->
        run = lock(id, site_id)
        if free?(run), do: change(run, :system_take, %{claim: claim}), else: :taken
      end)

    if answer == :taken, do: :taken, else: {:ok, answer}
  end

  defp free?(%{state: :waiting}), do: true
  defp free?(%{state: :running, beat_at: nil}), do: true

  defp free?(%{state: :running, beat_at: at}),
    do: DateTime.diff(DateTime.utc_now(), at, :second) > 120

  defp free?(_over_or_gone), do: false

  defp done(%{task: task} = run) do
    memo = :ets.new(:commerce_io, [:set, :public])

    try do
      with {:ok, map, scope} <- scope(run, memo) do
        case task do
          :export -> Exporting.go(map, scope)
          :import -> Importing.go(map, scope)
        end
      end
    catch
      kind, reason ->
        Failure.log("an import or export", kind, reason, __STACKTRACE__)
        let_go(run)
        :erlang.raise(kind, reason, __STACKTRACE__)
    after
      :ets.delete(memo)
    end
    |> case do
      :ok -> {run, :system_finish, %{}}
      :stopped -> {run, :stopped, %{}}
      {:error, sentence} -> {run, :system_fail, %{why: sentence}}
    end
  end

  defp scope(%{site_id: site_id, asked_by_id: person, list: list} = run, memo) do
    user = Ash.get!(User, person, authorize?: false, load: [:permissions], tenant: nil)

    with {:ok, map} <- Lists.fetch(list),
         true <- of_store?(user, site_id) and Lists.open_to?(map, user) do
      opts = [{:context, @inside} | Reader.acting(user, site_id)]

      {:ok, map,
       %{
         run: run,
         site_id: site_id,
         user: opts[:actor],
         opts: opts,
         try?: run.try,
         last?: false,
         columns: map.columns(site_id),
         memo: memo
       }}
    else
      _not_theirs ->
        {:error, gettext("You may not open this list any more, so nothing was read or written.")}
    end
  end

  defp of_store?(%{site_id: nil}, _site_id), do: true
  defp of_store?(%{site_id: own}, site_id), do: own == site_id

  defp ended({_run, :stopped, _why}), do: :ok

  defp ended({run, action, why}) do
    case through(run, fn run -> change(run, action, why) end) do
      {:ok, run} -> Ended.tell(run)
      :stopped -> :ok
    end
  end

  @doc """
  Runs `fun` with the run locked, in one transaction, while this job still has it. `fun` answers the changed run, `{:undo, answer}` to
  take back all it wrote, or raises. An action in it that is refused takes back everything at once, and the answer is why
  (`{:refused, error}`).
  """
  @spec through(struct(), (struct() -> struct() | {:undo, term()})) ::
          {:ok, struct()} | {:undone, term()} | {:refused, Exception.t()} | :stopped
  def through(%{id: id, site_id: site_id, claim: claim}, fun) do
    Run
    |> Ash.transact(fn ->
      case lock(id, site_id) do
        %{state: :running, claim: ^claim} = run ->
          run |> fun.() |> kept()

        _stopped_or_another_job_s ->
          :stopped
      end
    end)
    |> case do
      {:ok, :stopped} -> :stopped
      {:ok, run} -> {:ok, run}
      {:error, error} -> {:refused, error}
    end
  catch
    {:undo, answer} -> {:undone, answer}
  end

  defp kept({:undo, answer}), do: throw({:undo, answer})
  defp kept(changed), do: changed

  @doc "Notes on the run what `facts` say, with its sign of life."
  @spec note(struct(), map()) :: struct()
  def note(run, facts), do: change(run, :system_note, facts)

  @doc "Ends a run whose job failed for good."
  @spec give_up(struct()) :: :ok
  def give_up(%{id: id, site_id: site_id}) do
    why =
      gettext(
        "Something went wrong on our side, a few times in a row. “Go on” takes it up where it was."
      )

    {:ok, ended} =
      Ash.transact(Run, fn ->
        case lock(id, site_id) do
          %{state: state} = run when state in [:waiting, :running] ->
            change(run, :system_fail, %{why: why})

          _over_or_gone ->
            nil
        end
      end)

    if ended, do: Ended.tell(ended), else: :ok
  end

  defp let_go(run), do: through(run, &change(&1, :system_let_go, %{}))

  defp lock(id, site_id) do
    Run
    |> Ash.Query.for_read(:system_lock, %{id: id}, tenant: site_id, authorize?: false)
    |> Ash.read_one!()
  end

  defp change(%{site_id: site_id} = run, action, facts) do
    run
    |> Ash.Changeset.for_update(action, facts, tenant: site_id, authorize?: false)
    |> Ash.update!()
  end
end
