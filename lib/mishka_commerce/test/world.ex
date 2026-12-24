# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.World do
  @moduledoc """
  Stores, the people in them and the things a test made, in one value that goes through the test as a
  pipe: each function takes the world and answers it.

      world()
      |> store(:kiln)
      |> person(:owner)
      |> act("pauses the shop", &MishkaCommerce.pause(profile(&1), as(&1)))
      |> assert_ok()

  Everything is in the sandbox of the test, and every store is its own site, so tests run side by side.

  ## One store, one person at a time

  `store/2` and `person/2` make one the first time a name is used, and go back to it after. What comes
  next is in that store, as that person. A new store has nobody in it until `person/2`, and what is
  done with nobody is done as a visitor.

  ## What happened

  `act/3` runs one step and keeps what it answered. The assertions
  (`MishkaCommerce.Test.Assertions`) then look at that answer and at the news since that step: the
  notices told, the questions refused, the topics announced. A failed assertion prints `story/1`.

  ## Verbs of an area

      defmodule MishkaCommerce.Test.Buyers do
        import MishkaCommerce.Test.World

        def customer(world, name) do
          thing(world, name, fn world -> create!(world, Customer, %{name: name}) end)
        end
      end
  """

  use GuardedStruct

  alias MishkaCmsCore.Runtime.States.SettingsState
  alias MishkaCommerce.Dev.{Samples, SampleStore}
  alias MishkaCommerce.PluginRun
  alias MishkaCommerce.Test
  alias MishkaCommerce.Topics

  @samples [:kiln, :matcha, :dar]
  @news [[:mishka_cms, :commerce_plugin, :told], [:mishka_cms, :commerce_plugin, :refused]]
  @details %{legal_name: "The Test Shop Ltd", address: "1 Test Street"}
  @patience 5_000

  guardedstruct do
    field :stores, map(), default: %{}, doc: "Each store by its name."
    field :here, atom(), doc: "The name of the current store."
    field :people, map(), default: %{}, doc: "Each person, by the store's name and their own."
    field :me, atom(), doc: "The name of the current person, nil for a visitor."
    field :things, map(), default: %{}, doc: "What the test made, by the name it gave it."
    field :last, any(), doc: "What the last step answered."

    field :news, list(),
      default: [],
      doc: "What was told, refused and announced since the last step."

    field :steps, list(), default: [], doc: "Each step in words, the last one first."
  end

  @doc "An empty world."
  @spec world() :: t()
  def world do
    {:ok, world} = builder(%{})
    world
  end

  @doc """
  Goes to the store `name`, which is made and opened the first time.

  `:kiln`, `:matcha` and `:dar` are the stores of the sample world with their currency, languages and
  details (`MishkaCommerce.Dev.Samples`), and hold no rows. Any other name is a plain store in US
  dollars and English. `facts` change what it starts with: `languages:`, and what
  `MishkaCommerce.set_up_store/2` takes (`currency:`, `time_zone:`, `weight_unit:`, ...).

      world() |> store(:tea, currency: "JPY", languages: ["ja", "en"])
  """
  @spec store(t(), atom(), keyword()) :: t()
  def store(%__MODULE__{stores: stores} = world, name, facts \\ []) when is_atom(name) do
    if is_map_key(stores, name),
      do: %{world | here: name, me: nil},
      else: opened(world, name, Map.merge(start(name), Map.new(facts)))
  end

  defp start(name) when name in @samples do
    sample = name |> Atom.to_string() |> Samples.store()
    sample |> SampleStore.facts() |> Map.put(:languages, sample.languages)
  end

  defp start(_name), do: @details

  defp opened(world, name, facts) do
    {languages, details} = Map.pop(facts, :languages)
    %{site: site, profile: profile} = store = Test.store()
    speak(site.id, languages)
    Test.watch_telemetry(@news, site.id)
    Topics.subscribe(Topics.areas(), site.id)
    ready = %{store | profile: MishkaCommerce.set_up_store!(profile, details, authorize?: false)}

    drop_news(%{world | here: name, me: nil, stores: Map.put(world.stores, name, ready)})
  end

  @doc "The site of the current store publishes these languages from now on, the main one first."
  @spec speaks(t(), [String.t()]) :: t()
  def speaks(world, languages) do
    world |> site_id() |> speak(languages)
    world
  end

  defp speak(_site_id, nil), do: :ok

  defp speak(site_id, languages),
    do: SettingsState.put(site_id, "site.languages", %{"value" => languages})

  @doc "The current store: its site and its profile as it was made (`profile/1` reads it now)."
  @spec store(t()) :: Test.store()
  def store(%__MODULE__{here: nil}),
    do: raise(ArgumentError, "the world has no store yet: pipe it through store/2 first")

  def store(%__MODULE__{stores: stores, here: here}), do: Map.fetch!(stores, here)

  @doc "The current store's id, the tenant of its rows."
  @spec site_id(t()) :: String.t()
  def site_id(world), do: store(world).site.id

  @doc "A time zone where it is another day than in UTC right now, for what has to keep the day of the store."
  @spec another_day() :: String.t()
  def another_day,
    do: if(DateTime.utc_now().hour < 11, do: "Pacific/Pago_Pago", else: "Pacific/Kiritimati")

  @doc "The current store's profile as it is now."
  @spec profile(t()) :: struct()
  def profile(world), do: MishkaCommerce.store_profile!(tenant: site_id(world), authorize?: false)

  @doc """
  What comes next is done by this person of the current store, who is made the first time:

    * `:owner` holds the whole shop, `:master` the whole install, `:nobody` nothing;
    * a ready set of `MishkaCommerce.Permissions.roles/0`: `:packer`, `:support`, ...;
    * any other name with what they hold: `person(world, :clerk, ["admin:dashboard:commerce:order"])`;
    * `:visitor` is not signed in.
  """
  @spec person(t(), atom(), [String.t()] | nil) :: t()
  def person(world, name, holds \\ nil)
  def person(%__MODULE__{} = world, :visitor, nil), do: %{world | me: nil}

  def person(%__MODULE__{here: here, people: people} = world, name, holds) when is_atom(name) do
    met =
      Map.put_new_lazy(people, {here, name}, fn -> Test.actor(store(world), holds || name) end)

    %{world | me: name, people: met}
  end

  @doc "The current person, nil for a visitor."
  @spec person(t()) :: struct() | nil
  def person(%__MODULE__{me: nil}), do: nil
  def person(%__MODULE__{me: me, here: here, people: people}), do: Map.fetch!(people, {here, me})

  @doc "The options of a call made in the current store by the current person."
  @spec as(t()) :: [tenant: String.t(), actor: struct() | nil]
  def as(world), do: [tenant: site_id(world), actor: person(world)]

  @doc "Keeps `value`, or what a function of the world answers, under `name`."
  @spec thing(t(), term(), (t() -> term()) | term()) :: t()
  def thing(%__MODULE__{} = world, name, make) when is_function(make, 1),
    do: thing(world, name, make.(world))

  def thing(%__MODULE__{things: things} = world, name, value),
    do: %{world | things: Map.put(things, name, value)}

  @doc "The thing kept under `name`."
  @spec thing(t(), term()) :: term()
  def thing(%__MODULE__{things: things}, name), do: Map.fetch!(things, name)

  @doc "Reads the row kept under `name` again."
  @spec refresh(t(), term()) :: t()
  def refresh(world, name),
    do:
      thing(
        world,
        name,
        Ash.reload!(thing(world, name), tenant: site_id(world), authorize?: false)
      )

  @doc """
  One step: runs `fun` with the world and keeps what it answered. `what` says it in words, for
  `story/1`. With `keep:` an `{:ok, thing}` is kept under that name too.

      act(world, "places the order", &MishkaCommerce.place_order(cart(&1), as(&1)), keep: :order)
  """
  @spec act(t(), String.t(), (t() -> term()), keyword()) :: t()
  def act(%__MODULE__{} = world, what, fun, opts \\ []) when is_binary(what) do
    before = drop_news(world)
    answer = fun.(before)
    step = "#{here(before)}: #{who(before)} #{what} -> #{outcome(answer)}"
    done = %{before | last: answer, steps: [step | before.steps]}
    done |> heard() |> kept(answer, opts[:keep])
  end

  defp kept(world, {:ok, thing}, name) when not is_nil(name), do: thing(world, name, thing)
  defp kept(world, _answer, _name), do: world

  defp here(%{here: nil}), do: "nowhere"
  defp here(%{here: here}), do: here

  defp who(%{me: nil}), do: "a visitor"
  defp who(%{me: me}), do: me

  defp outcome(answer) do
    case refusal(answer) do
      nil -> "done"
      sentences -> "refused: " <> Enum.join(sentences, "; ")
    end
  end

  @doc """
  Why an answer is a refusal, as sentences, or nil when it is none: what a plugin's refusal says, what
  a form would show for an error of Ash, `"forbidden"` for a person who may not.
  """
  @spec refusal(term()) :: [String.t()] | nil
  def refusal({:refuse, sentence}), do: [sentence]
  def refusal({:error, %Ash.Error.Forbidden{}}), do: ["forbidden"]
  def refusal({:error, %{errors: [_ | _] = errors}}), do: Enum.flat_map(errors, &sentences/1)
  def refusal({:error, reason}), do: sentences(reason)
  def refusal(:error), do: ["error"]
  def refusal(_done), do: nil

  defp sentences(text) when is_binary(text), do: [text]

  defp sentences(%{__struct__: _error} = error) do
    case AshPhoenix.FormData.Error.impl_for(error) do
      nil -> [inspect(error.__struct__)]
      form -> error |> form.to_form_error() |> List.wrap() |> Enum.map(&worded/1)
    end
  end

  defp sentences(reason), do: [inspect(reason)]

  defp worded({field, text, vars}) do
    said =
      Enum.reduce(vars, text, fn {key, value}, text ->
        String.replace(text, "%{#{key}}", fn _name -> inspect_text(value) end)
      end)

    "#{field} #{said}"
  end

  defp inspect_text(value) when is_binary(value), do: value
  defp inspect_text(value), do: inspect(value)

  @doc """
  The world with its news read: every notice told from this test so far has reached its listeners.
  It waits for the processes that tell them to end, and guesses no delay. What waits in the database for its job
  (`MishkaCommerce.Extend.Happening`) is handed over too.
  """
  @spec listen(t()) :: t()
  def listen(%__MODULE__{} = world) do
    settle()
    Oban.drain_queue(queue: :commerce_told)
    heard(world)
  end

  defp heard(world) do
    settle()
    %{world | news: world.news ++ read(mine(world))}
  end

  defp mine(%{stores: stores}),
    do: Map.new(stores, fn {name, %{site: site}} -> {site.id, name} end)

  defp drop_news(world) do
    settle()
    _told_before = read(mine(world))
    %{world | news: []}
  end

  # A notice is told in a process of its own that names this one among its callers, except in the
  # moment it starts, when it names nobody yet: such a one is waited for too.
  defp settle do
    test = self()

    PluginRun.supervisor()
    |> Task.Supervisor.children()
    |> Enum.filter(&told_by?(&1, test))
    |> Enum.each(&ended/1)
  end

  defp told_by?(pid, test) do
    with {:dictionary, held} <- Process.info(pid, :dictionary),
         {:"$callers", callers} <- List.keyfind(held, :"$callers", 0) do
      test in callers
    else
      _ended_or_starting -> true
    end
  end

  defp ended(pid) do
    ref = Process.monitor(pid)

    receive do
      {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
    after
      @patience -> raise "a plugin still runs after #{@patience} ms: #{inspect(pid)}"
    end
  end

  defp read(mine) do
    receive do
      {:telemetry, [_, _, kind], _count, %{site_id: id} = said}
      when kind in [:told, :refused] and is_map_key(mine, id) ->
        [Map.put(said, :kind, kind) | read(mine)]

      {:heard, event, %{site_id: id} = payload} when is_map_key(mine, id) ->
        [%{kind: :heard, event: event, site_id: id, payload: payload} | read(mine)]

      {:commerce, area, moment, %{site_id: id} = row} when is_map_key(mine, id) ->
        [%{kind: :announced, area: area, moment: moment, site_id: id, id: row.id} | read(mine)]
    after
      0 -> []
    end
  end

  @doc """
  The world in words, one line a step, for a person to read when a test fails:

      kiln: packer renames the store -> refused: forbidden
      kiln: owner renames the store -> done
        announced store changed
  """
  @spec story(t()) :: String.t()
  def story(%__MODULE__{steps: []}), do: "Nothing has been done yet."

  def story(%__MODULE__{steps: steps, news: news}),
    do: steps |> Enum.reverse(Enum.map(news, &line/1)) |> Enum.join("\n")

  defp line(%{kind: :announced, area: area, moment: moment}), do: "  announced #{area} #{moment}"
  defp line(%{kind: kind, event: event}), do: "  #{kind} #{event}"

  @doc "Puts `plugin` in for the current store alone (`MishkaCommerce.Test.plug_in/2`)."
  @spec plug_in(t(), module()) :: t()
  def plug_in(world, plugin), do: tap(world, &Test.plug_in(store(&1), plugin))

  @doc "Turns the plugin `key` on or off for the current store."
  @spec switch(t(), String.t(), boolean()) :: t()
  def switch(world, key, on?), do: tap(world, &Test.switch!(store(&1), key, on?))

  @doc "Sets a setting of the current store."
  @spec setting(t(), String.t(), term()) :: t()
  def setting(world, key, value), do: tap(world, &Test.put!(store(&1), key, value))

  @doc """
  A plugin of the current store answers the question `event` with `fun`
  (`MishkaCommerce.Test.answer/3`):

      world |> answer(Events.order_before_place(), fn _payload -> {:refuse, "Not today."} end)
  """
  @spec answer(t(), String.t(), (map() -> term())) :: t()
  def answer(world, event, fun), do: tap(world, &Test.answer(store(&1), event, fun))

  @doc "Hears the notice `event` in the current store with its payload, for `assert_told/3`."
  @spec hear(t(), String.t()) :: t()
  def hear(world, event), do: tap(world, &Test.hear(store(&1), event))
end
