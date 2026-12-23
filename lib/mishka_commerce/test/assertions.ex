# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Assertions do
  @moduledoc """
  Assertions on what a step did, for a pipe over a `MishkaCommerce.Test.World`. Each takes the world and
  answers it, looks at an effect and never at a whole struct, and prints the world's story when it
  fails.

  | On | Assertion |
  |---|---|
  | the answer | `assert_ok/1`, `assert_refused/2`, `assert_forbidden/1` |
  | the news since the last `act/3` | `assert_told/3`, `refute_told/2`, `assert_announced/3` |
  | the rows of every store | `assert_unchanged/2`, `assert_changes/3` |
  | the work queued | `assert_job/3` |
  | the cost | `assert_queries/3` |
  | the sentences of a resource in "Last changes" | `assert_in_words/1` |

  An area's own (a stock count, an order's total, a mail) come as plain functions of the same shape.
  """

  import ExUnit.Assertions

  alias Ash.Resource.Info
  alias MishkaCmsCore.Test.Text
  alias MishkaCommerce.Store.Helpers.ChangeWords
  alias MishkaCommerce.Test
  alias MishkaCommerce.Test.World

  @typedoc "What `assert_changes/3` expects of a resource: how many rows were made, changed and gone."
  @type counts :: %{
          optional(:made) => non_neg_integer(),
          optional(:changed) => non_neg_integer(),
          optional(:gone) => non_neg_integer()
        }

  @doc "The last step was not refused."
  @spec assert_ok(World.t()) :: World.t()
  def assert_ok(%World{last: last} = world) do
    case World.refusal(last) do
      nil -> world
      _refused -> fail(world, "The last step was refused.")
    end
  end

  @doc """
  The last step was refused. With `why`, a text or a regex, a sentence the person reads has it.
  """
  @spec assert_refused(World.t(), String.t() | Regex.t() | nil) :: World.t()
  def assert_refused(%World{last: last} = world, why \\ nil),
    do: refused(World.refusal(last), why, world)

  defp refused(nil, _why, world), do: fail(world, "The last step was not refused.")
  defp refused(_sentences, nil, world), do: world

  defp refused(sentences, why, world) do
    if Enum.any?(sentences, &(Text.unmarked(&1) =~ why)),
      do: world,
      else: fail(world, "The last step was refused, and not with #{inspect(why)}.")
  end

  @doc "The last step was refused because the person may not do it."
  @spec assert_forbidden(World.t()) :: World.t()
  def assert_forbidden(%World{last: {:error, %Ash.Error.Forbidden{}}} = world), do: world
  def assert_forbidden(world), do: fail(world, "The last step was not forbidden.")

  @doc """
  The notice `event` was told once in the current store since the last step. `check` is given its
  payload, and needs `MishkaCommerce.Test.World.hear/2` before the step:

      |> hear(Events.order_paid())
      |> act("pays", &pay/1)
      |> assert_told(Events.order_paid(), &assert(&1.order.state == :paid))
  """
  @spec assert_told(World.t(), String.t(), (map() -> term()) | nil) :: World.t()
  def assert_told(world, event, check \\ nil) do
    heard = World.listen(world)

    case news(heard, :told, event) do
      [_once] -> payload!(heard, event, check)
      told -> fail(heard, "#{event} was told #{length(told)} times, not once.")
    end
  end

  defp payload!(world, _event, nil), do: world

  defp payload!(world, event, check) do
    case news(world, :heard, event) do
      [%{payload: payload} | _more] ->
        check.(payload)
        world

      [] ->
        fail(world, "Nothing heard #{event}: pipe the world through hear/2 before the step.")
    end
  end

  @doc "The notice `event` was not told in the current store since the last step."
  @spec refute_told(World.t(), String.t()) :: World.t()
  def refute_told(world, event) do
    heard = World.listen(world)

    case news(heard, :told, event) do
      [] -> heard
      _told -> fail(heard, "#{event} was told.")
    end
  end

  defp news(world, kind, event) do
    site_id = World.site_id(world)
    Enum.filter(world.news, &match?(%{kind: ^kind, event: ^event, site_id: ^site_id}, &1))
  end

  @doc "The pages of the current store were told `moment` of `area` (`MishkaCommerce.Topics`)."
  @spec assert_announced(World.t(), String.t(), atom()) :: World.t()
  def assert_announced(world, area, moment) do
    heard = World.listen(world)
    site_id = World.site_id(world)
    said = %{kind: :announced, area: area, moment: moment, site_id: site_id}

    if Enum.any?(heard.news, &(Map.take(&1, Map.keys(said)) == said)),
      do: heard,
      else: fail(heard, "The pages were not told #{area} #{moment}.")
  end

  @doc "`step`, a function from the world to the world, leaves every row of every store as it was."
  @spec assert_unchanged(World.t(), (World.t() -> World.t())) :: World.t()
  def assert_unchanged(world, step), do: assert_changes(world, %{}, step)

  @doc "Every change `resource` writes in the history has a sentence of its own (`MishkaCommerce.Store.Told`)."
  @spec assert_in_words(Ash.Resource.t()) :: Ash.Resource.t()
  def assert_in_words(resource) do
    assert ChangeWords.missing(resource) == [],
           "\"Last changes\" has no sentence for these actions of #{inspect(resource)}"

    resource
  end

  @doc """
  `step` changes these rows and no other, in all the stores of the world:

      assert_changes(world, %{Order => %{made: 1}, Stock => %{changed: 2}}, &place/1)

  It compares every resource of Commerce, and of the domains in `domains:`, that belongs to a store.
  """
  @spec assert_changes(
          World.t(),
          %{optional(Ash.Resource.t()) => counts()},
          (World.t() -> World.t()),
          keyword()
        ) :: World.t()
  def assert_changes(world, expected, step, opts \\ []) do
    resources = [MishkaCommerce | Keyword.get(opts, :domains, [])] |> Enum.flat_map(&kept/1)
    before = rows(world, resources)
    %World{} = stepped = step.(world)

    changed =
      stepped
      |> rows(resources)
      |> Enum.map(fn {name, now} -> {name, diff(before[name], now)} end)

    counted = for {name, [_ | _] = diff} <- changed, into: %{}, do: {name, counts(diff)}

    if counted == expected,
      do: stepped,
      else: fail(stepped, unexpected(expected, counted, changed))
  end

  defp kept(domain) do
    for resource <- Ash.Domain.Info.resources(domain),
        Info.data_layer(resource) == AshPostgres.DataLayer,
        Info.multitenancy_attribute(resource) == :site_id,
        do: resource
  end

  defp rows(%World{stores: stores}, resources) do
    for resource <- resources, into: %{} do
      names = resource |> Info.attributes() |> Enum.map(& &1.name)
      key = Info.primary_key(resource)

      held =
        for {_name, %{site: site}} <- stores,
            row <- Ash.read!(resource, tenant: site.id, authorize?: false, page: false),
            into: %{},
            do: {Map.take(row, key), Map.take(row, names)}

      {resource, held}
    end
  end

  defp diff(before, now) do
    for key <- Enum.uniq(Map.keys(before) ++ Map.keys(now)),
        before[key] != now[key],
        do: {before[key], now[key]}
  end

  defp counts(diff), do: Enum.frequencies_by(diff, &kind/1)

  defp kind({nil, _made}), do: :made
  defp kind({_gone, nil}), do: :gone
  defp kind({_before, _now}), do: :changed

  defp unexpected(expected, counted, changed) do
    lines =
      for {resource, diff} <- changed, one <- diff, do: "  #{inspect(resource)} #{described(one)}"

    """
    Expected #{inspect(expected)}, and the step did #{inspect(counted)}:
    #{Enum.join(lines, "\n")}\
    """
  end

  defp described({nil, now}), do: "made #{inspect(now[:id])}"
  defp described({before, nil}), do: "gone #{inspect(before[:id])}"

  defp described({before, now}) do
    fields =
      for {name, value} <- now, before[name] != value, name != :updated_at do
        "#{name} #{inspect(before[name])} -> #{inspect(value)}"
      end

    "changed #{inspect(now[:id])}: #{Enum.join(fields, ", ")}"
  end

  @doc "A job of `worker` waits with these `args` among its own."
  @spec assert_job(World.t(), module(), map()) :: World.t()
  def assert_job(world, worker, args \\ %{}) do
    repo = Application.fetch_env!(:mishka_cms_core, :repo)

    case Oban.Testing.all_enqueued(repo, worker: worker, args: args) do
      [] -> fail(world, "No job of #{inspect(worker)} waits with #{inspect(args)}.")
      _waiting -> world
    end
  end

  @doc "`step` makes at most `most` queries, whatever the number of rows."
  @spec assert_queries(World.t(), non_neg_integer(), (World.t() -> World.t())) :: World.t()
  def assert_queries(world, most, step) do
    case Test.queries(fn -> step.(world) end) do
      {%World{} = stepped, made} when made <= most -> stepped
      {stepped, made} -> fail(stepped, "The step made #{made} queries, more than #{most}.")
    end
  end

  @spec fail(World.t(), String.t()) :: no_return()
  defp fail(world, why), do: flunk(why <> "\n\n" <> World.story(world))
end
