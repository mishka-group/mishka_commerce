# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.StructFields do
  @moduledoc """
  A whole settings form made from a guarded_struct: a plugin's settings, a provider's keys. One control for
  each field of the struct, its kind and limits read from the struct itself, so a plugin writes no form.

      field :settings, MishkaCommerceWeb.FieldTypes.StructFields do
        options fn state -> StructFields.options(state, :settings, struct: MyPlugin.Settings) end
      end

  The field is a map attribute with text keys, `sensitive? true` when it holds a secret. `options/3` reads
  from the record which secrets are kept, and takes:

    * `:struct` - the guarded_struct module, needed
    * `:words` - what to call each field, `%{url: %{label: "Address", help: "...", unit: "days"}}`. Without
      it the struct's own `words/0` is read, then the field's `hint`, and last its name in plain words. A
      choice's labels are its `:choices`, `%{"daily" => "Every day"}`
    * `:hints` - for secrets kept elsewhere than in the record, such as a provider's keys in the settings:
      what is safe to show of each, `%{api_key: Settings.secret_hint(key, site_id)}`

  ## Secrets

  Which fields are secret the struct says (`MishkaCommerce.Helpers.Secret.names/1`), to the form and to the
  save alike. A secret never goes back to the browser, not the kept one and not one just typed: its box is drawn empty and
  the browser alone holds what is typed in it. In the value it is a `MishkaCommerce.Helpers.Secret`, which no
  log can read, and the action's `MishkaCommerce.Resources.Changes.SealSecrets` seals it. A box left empty is
  not in the value, so the old one stays. "Remove the saved one", under a kept secret the struct can do
  without, puts `nil` in the value, which takes it away.

  | The struct says | The person sees |
  |---|---|
  | `boolean()` | a switch |
  | `enum=` | a list of its choices |
  | `integer()`, `float()` | a number, held to `min_len` and `max_len` |
  | `list(String.t())` | a box with one on each line |
  | a text over 200 characters | a box of several lines |
  | another text | one line |

  What the struct refuses is said under that field in plain words. A nested struct is not drawn: a settings
  struct is flat.
  """

  @behaviour MishkaGervaz.Form.Behaviours.FieldType

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Helpers.{Secret, TypedNumber}
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaCommerceWeb.UIAdapter.Pieces
  alias MishkaGervaz.Helpers

  @problems "problems"
  @sealed "password_fields"
  @forget "forget"

  @doc "The options of the field `name` of the form in `state`: `opts`, and which secrets are kept already."
  @spec options(map(), atom(), keyword()) :: keyword()
  def options(state, name, opts) do
    record = record(state)
    held = record |> Map.get(name) |> texts()

    in_record =
      for secret <- opts |> Keyword.fetch!(:struct) |> Secret.names(),
          kept = kept(record, name, secret, held[secret]),
          into: %{},
          do: {secret, kept}

    hinted =
      for {secret, hint} <- opts[:hints] || %{},
          is_binary(hint) or hint == :unreadable,
          into: %{},
          do: {to_string(secret), hint}

    Keyword.put(opts, :kept, Map.merge(in_record, hinted))
  end

  defp kept(%_resource{} = record, name, secret, sealed),
    do: Secret.kept(sealed, Secret.place(record, name, secret))

  defp kept(_no_record, _name, _secret, _sealed), do: false

  defp record(%{form: %{data: %_resource{} = record}}), do: record
  defp record(_no_record), do: %{}

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)
    held = texts(assigns.value)

    problems = texts(held[@problems])

    keys =
      for %{name: name} = key <- keys(options) do
        Map.merge(key, %{
          id: "#{assigns.id}-#{key.name}",
          input: input(assigns.name, key),
          value: shown_value(key, held),
          kept: Map.get(options[:kept] || %{}, key.name, false),
          forgotten: match?(%{^name => nil}, held),
          problem: problems[key.name]
        })
      end

    assigns =
      assign(assigns,
        keys: keys,
        round: Pieces.round(assigns.state),
        forget: "#{assigns.name}[#{@forget}][]"
      )

    ~H"""
    <div
      id={@id}
      role="group"
      data-heads-itself
      data-role="commerce-struct-fields"
      class="grid grid-cols-1 gap-x-4 gap-y-[15px] sm:grid-cols-2"
    >
      <div
        :for={key <- @keys}
        data-key={key.name}
        class={["min-w-0", key.kind in [:switch, :lines, :long] && "sm:col-span-full"]}
      >
        <UIAdapter.toggle_input
          :if={key.kind == :switch}
          id={key.id}
          name={key.input}
          label={key.label}
          note={key.help}
          checked={key.value in [true, "true"]}
          disabled={@disabled}
        />
        <UIAdapter.field_wrapper
          :if={key.kind != :switch}
          for={key.id}
          label={key.label}
          required={key.required and key.kept == false}
          description={key.help}
        >
          <.control key={key} disabled={@disabled} round={@round} />
        </UIAdapter.field_wrapper>
        <div :if={key.kind == :secret and key.kept != false and not key.required} class="mt-[7px]">
          <UIAdapter.checkbox
            id={key.id <> "-forget"}
            name={@forget}
            value={key.name}
            checked={key.forgotten}
            label={gettext("Remove the saved one")}
            disabled={@disabled}
          />
        </div>
        <UIAdapter.field_error :if={key.problem} id={key.id <> "-problem"} errors={[key.problem]} />
      </div>
    </div>
    """
  end

  defp control(%{key: %{kind: :secret}} = assigns) do
    ~H"""
    <UIAdapter.secret_input
      id={@key.id}
      name={@key.input}
      kept={@key.kept}
      round={@round}
      disabled={@disabled}
      described_by={@key.problem && @key.id <> "-problem"}
    />
    """
  end

  defp control(%{key: %{kind: :choice}} = assigns) do
    ~H"""
    <UIAdapter.select
      id={@key.id}
      name={@key.input}
      value={to_string(@key.value)}
      options={@key.choices}
      prompt={if !@key.required and is_nil(@key.default), do: gettext("Not set")}
      disabled={@disabled}
    />
    """
  end

  defp control(%{key: %{kind: kind}} = assigns) when kind in [:lines, :long] do
    ~H"""
    <UIAdapter.textarea
      id={@key.id}
      name={@key.input}
      value={lines(@key.value)}
      rows={3}
      disabled={@disabled}
      phx_debounce={300}
    />
    """
  end

  defp control(assigns) do
    ~H"""
    <span class={["flex items-center gap-2", @key.kind == :text && "[&>div]:grow"]}>
      <UIAdapter.text_input
        id={@key.id}
        name={@key.input}
        value={@key.value}
        inputmode={if @key.kind in [:whole, :number], do: "decimal"}
        maxlength={@key.kind == :text && @key.most}
        disabled={@disabled}
        phx_debounce={300}
      />
      <span :if={@key.unit} class="flex-none text-xs font-semibold text-[#6f6d68]">{@key.unit}</span>
    </span>
    """
  end

  defp lines(value) when is_list(value), do: Enum.join(value, "\n")
  defp lines(value), do: value

  # What Phoenix leaves out of its log by name (`:filter_parameters`) covers every secret here.
  defp input(name, %{kind: :secret} = key), do: "#{name}[#{@sealed}][#{key.name}]"
  defp input(name, key), do: "#{name}[#{key.name}]"

  defp shown_value(%{kind: :secret}, _held), do: nil
  defp shown_value(%{name: name, default: default}, held), do: Map.get(held, name, default)

  defp texts(%_struct{} = struct), do: struct |> Map.from_struct() |> texts()
  defp texts(%{} = map), do: Map.new(map, fn {key, value} -> {to_string(key), value} end)
  defp texts(_none), do: %{}

  @doc "The controls the struct of `options` makes, in its order."
  @spec keys(keyword()) :: [map()]
  def keys(options) do
    struct = Keyword.fetch!(options, :struct)
    words = options[:words] || own_words(struct)
    secrets = Secret.names(struct)

    for %{kind: :field, name: name} = field <- struct.__fields__() do
      said = Map.get(words, name, %{})
      checks = checks(field)
      text = to_string(name)

      %{
        name: text,
        atom: name,
        kind: kind(field, checks, text in secrets),
        label: said[:label] || Helpers.humanize(name),
        help: said[:help] || hint(field),
        unit: said[:unit],
        choices: choices(checks[:enum], said[:choices] || %{}),
        values: checks[:enum] || [],
        required: name in struct.enforce_keys(),
        default: field[:default],
        least: checks[:min_len],
        most: checks[:max_len]
      }
    end
  end

  defp own_words(struct),
    do: if(Helpers.exports?(struct, :words, 0), do: struct.words(), else: %{})

  defp hint(%{hint: hint}) when is_binary(hint), do: Gettext.gettext(MishkaCmsCore.Gettext, hint)
  defp hint(_field), do: nil

  defp checks(%{__derive_ops__: %{validate: checks}}) when is_list(checks),
    do: checks |> Enum.filter(&is_tuple/1) |> Map.new()

  defp checks(_field), do: %{}

  defp kind(_field, _checks, true), do: :secret
  defp kind(_field, %{enum: _values}, _secret?), do: :choice

  defp kind(%{type: type}, checks, _secret?) do
    cond do
      type =~ "boolean" -> :switch
      type =~ ~r/\A(list\(|\[)/ -> :lines
      type =~ "integer" -> :whole
      type =~ ~r/float|number/ -> :number
      (checks[:max_len] || 0) > 200 -> :long
      true -> :text
    end
  end

  defp choices(nil, _words), do: []

  defp choices(values, words) do
    for value <- values,
        do: {words[to_string(value)] || Helpers.humanize(value), to_string(value)}
  end

  @impl true
  def parse_params(value, %{options: options} = config) do
    posted = texts(value)
    typed = Map.merge(posted, texts(posted[@sealed]))
    read = for key <- keys(options), do: {key, read(key, typed[key.name])}
    values = for {key, {:ok, value}} <- read, not is_nil(value), do: {key, value}
    removed = removed(read, typed, List.wrap(posted[@forget]))

    options
    |> problems(read, values, removed)
    |> open(read, config[:keep_blank] == true)
    |> held(typed, read, values)
    |> Map.merge(Map.new(removed, &{&1, nil}))
  end

  defp removed(read, typed, forget) do
    for {%{kind: :secret, name: name}, {:ok, nil}} <- read,
        name in forget or match?(%{^name => nil}, typed),
        do: name
  end

  defp problems(options, read, values, removed) do
    unread = for {key, {:error, sentence}} <- read, into: %{}, do: {key.name, sentence}
    empty = for {%{kind: :secret, name: name}, {:ok, nil}} <- read, do: name
    kept = Enum.filter(empty -- removed, &is_map_key(options[:kept] || %{}, &1))

    options
    |> Keyword.fetch!(:struct)
    |> refused(values, Enum.map(read, &elem(&1, 0)))
    |> Map.drop(kept)
    |> Map.merge(unread)
  end

  defp held(problems, _typed, _read, values) when problems == %{},
    do: Map.new(values, fn {key, value} -> {key.name, value} end)

  defp held(problems, typed, read, values) do
    secrets = for {%{kind: :secret} = key, value} <- values, into: %{}, do: {key.name, value}
    typed |> only_open(read) |> Map.merge(secrets) |> Map.put(@problems, problems)
  end

  # What was typed, for its box, but no secret.
  defp only_open(typed, read),
    do: Map.take(typed, for({key, _value} <- read, key.kind != :secret, do: key.name))

  # While the form is filled in, a box nobody has come to yet is not a mistake.
  defp open(problems, _read, false), do: problems

  defp open(problems, read, true),
    do: Map.drop(problems, for({key, {:ok, nil}} <- read, do: key.name))

  defp read(%{kind: :switch}, value), do: {:ok, value in [true, "true"]}

  defp read(%{kind: :choice, values: values}, value),
    do: {:ok, Enum.find(values, &(to_string(&1) == typed_text(value)))}

  defp read(%{kind: :lines}, values) when is_list(values),
    do: {:ok, Enum.filter(values, &is_binary/1)}

  defp read(%{kind: :lines}, value) do
    lines =
      value
      |> typed_text()
      |> to_string()
      |> String.split(["\r\n", "\n"], trim: true)
      |> Enum.map(&String.trim/1)

    {:ok, lines}
  end

  defp read(%{kind: kind}, value) when kind in [:whole, :number] and is_number(value),
    do: {:ok, value}

  defp read(%{kind: kind}, value) when kind in [:whole, :number] do
    case {typed_text(value), kind} do
      {nil, _kind} -> {:ok, nil}
      {text, :whole} -> text |> TypedNumber.read(decimals: 0) |> number(&Decimal.to_integer/1)
      {text, :number} -> text |> TypedNumber.read(decimals: 6) |> number(&Decimal.to_float/1)
    end
  end

  defp read(%{kind: :secret}, %Secret{} = secret), do: {:ok, secret}

  defp read(%{kind: :secret}, value) do
    case typed_text(value) do
      nil -> {:ok, nil}
      text -> {:ok, Secret.new(text)}
    end
  end

  defp read(_key, value), do: {:ok, typed_text(value)}

  defp number({:ok, number}, cast), do: {:ok, cast.(number)}

  defp number({:error, :too_many_decimals}, _cast),
    do: {:error, gettext("A whole number, with no decimals.")}

  defp number({:error, _unreadable}, _cast), do: {:error, gettext("Type a number in digits.")}

  defp typed_text(value) when is_atom(value) and not is_nil(value), do: to_string(value)

  defp typed_text(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      text -> text
    end
  end

  defp typed_text(_nothing), do: nil

  # The struct answers only with what is missing while something is. A blank stands in for it, so the
  # other mistakes are said in the same go.
  defp refused(struct, values, keys) do
    given = Map.new(values, fn {key, value} -> {key.atom, plain(value)} end)
    missing = Enum.filter(keys, &(&1.required and not is_map_key(given, &1.atom)))
    asked = Map.merge(given, Map.new(missing, &{&1.atom, blank(&1)}))

    errors =
      case struct.builder(asked) do
        {:ok, _built} -> []
        {:error, errors} -> List.wrap(errors)
      end

    errors
    |> Enum.flat_map(&said(&1, keys))
    |> Map.new()
    |> Map.merge(Map.new(missing, &{&1.name, gettext("Fill this in.")}))
  end

  defp plain(%Secret{} = secret), do: Secret.reveal(secret)
  defp plain(value), do: value

  defp blank(%{kind: :choice, values: [first | _values]}), do: first
  defp blank(%{kind: kind, least: least}) when kind in [:whole, :number], do: least || 0
  defp blank(%{kind: :lines}), do: []
  defp blank(_text), do: ""

  defp said(%{field: field} = error, keys) do
    case Enum.find(keys, &(&1.atom == field)) do
      nil -> []
      key -> [{key.name, sentence(error[:action], key, error[:message])}]
    end
  end

  defp said(_another, _keys), do: []

  defp sentence(action, _key, _message)
       when action in [:not_empty, :not_nil_value, :not_empty_string],
       do: gettext("Fill this in.")

  defp sentence(:max_len, %{kind: kind, most: most}, _message) when kind in [:whole, :number],
    do: gettext("{$most} or less.", most: Localized.number(most))

  defp sentence(:max_len, %{most: most}, _message),
    do:
      gettext(
        ".input {$most :number}\n.match $most\none {{{$most} character at most.}}\n* {{{$most} characters at most.}}",
        most: most
      )

  defp sentence(:min_len, %{kind: kind, least: least}, _message) when kind in [:whole, :number],
    do: gettext("{$least} or more.", least: Localized.number(least))

  defp sentence(:min_len, %{least: least}, _message),
    do:
      gettext(
        ".input {$least :number}\n.match $least\none {{{$least} character at least.}}\n* {{{$least} characters at least.}}",
        least: least
      )

  defp sentence(action, _key, _message) when action in [:url, :https_url],
    do: gettext("A web address, such as https://example.com.")

  defp sentence(action, _key, _message) when action in [:email, :email_r],
    do: gettext("An email address, such as name@example.com.")

  defp sentence(:enum, _key, _message), do: gettext("Pick one of the list.")

  # Words of others could repeat the secret.
  defp sentence(_action, %{kind: :secret}, _message),
    do: gettext("This does not look right. Check it and try again.")

  # A plugin's own validator writes for people. guarded_struct's own words name the field in code.
  defp sentence(action, key, message) when is_binary(message) do
    if action != :validator and String.contains?(message, "#{key.name} field"),
      do: gettext("This does not look right. Check it and try again."),
      else: message
  end

  defp sentence(_action, _key, _message),
    do: gettext("This does not look right. Check it and try again.")

  @doc "What was posted, each secret in it wrapped: for a form that holds it before `parse_params/2` reads it."
  @spec wrapped(map()) :: map()
  def wrapped(%{@sealed => %{} = secrets} = posted),
    do: %{posted | @sealed => Map.new(secrets, fn {name, text} -> {name, wrap(text)} end)}

  def wrapped(posted), do: posted

  defp wrap(text) when is_binary(text) and text != "", do: Secret.new(text)
  defp wrap(blank_or_wrapped), do: blank_or_wrapped

  @doc """
  A value of this field with no secret in it, posted or parsed, for a copy that is kept; and whether there was one. The
  names go too, since one with no text would take the saved secret away.
  """
  @spec without_secrets(term(), module() | nil) :: {map(), boolean()}
  def without_secrets(value, struct) do
    held = texts(value)
    names = if struct, do: Secret.names(struct), else: []

    {secret, open} =
      Enum.split_with(held, fn {name, value} ->
        name in names or name == @sealed or match?(%Secret{}, value)
      end)

    {Map.drop(Map.new(open), [@forget, @problems]), Enum.any?(secret, &typed_secret?/1)}
  end

  defp typed_secret?({@sealed, %{} = secrets}), do: Enum.any?(secrets, &typed_secret?/1)
  defp typed_secret?({_name, value}), do: value not in [nil, ""]

  @impl true
  def validate(%{@problems => _problems}, _config),
    do: {:error, gettext("A setting needs another look.")}

  def validate(value, _config), do: {:ok, value}

  @impl true
  def default_ui, do: %{type: :struct_fields}

  @doc "Each setting on a line of its own. A secret says only that it is set."
  @spec shown(term(), map(), map()) :: String.t() | nil
  def shown(value, field, state) do
    held = texts(value)

    lines =
      for key <- field |> Options.read(state) |> keys(),
          held = Map.get(held, key.name),
          held not in [nil, "", []],
          do: "#{key.label}: #{said_value(key, held)}"

    if lines == [], do: nil, else: Enum.join(lines, "\n")
  end

  defp said_value(%{kind: :secret}, _held), do: gettext("Set, not shown")
  defp said_value(%{kind: :switch}, _on), do: gettext("On")

  defp said_value(%{kind: :choice, choices: choices}, value) do
    Enum.find_value(choices, to_string(value), fn {label, one} ->
      one == to_string(value) && label
    end)
  end

  defp said_value(_key, values) when is_list(values), do: Localized.list(values)
  defp said_value(_key, value) when is_number(value), do: Localized.number(value)
  defp said_value(_key, value), do: to_string(value)
end
