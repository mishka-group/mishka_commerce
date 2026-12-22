# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.FieldTypes.StructFields do
  @moduledoc """
  A whole settings form made from a guarded_struct: a plugin's settings, a provider's keys. One control for
  each field of the struct, its kind and limits read from the struct itself, so a plugin writes no form.

      field :settings, MishkaCommerceWeb.FieldTypes.StructFields do
        options fn state -> [struct: MyPlugin.Settings, saved: MyPlugin.saved_secrets(state)] end
      end

  The field is a map attribute with text keys. `options` is a keyword list:

    * `:struct` - the guarded_struct module, needed
    * `:words` - what to call each field, `%{url: %{label: "Address", help: "...", unit: "days"}}`. Without
      it the struct's own `words/0` is read, then the field's `hint`, and last its name in plain words. A
      choice's labels are its `:choices`, `%{"daily" => "Every day"}`
    * `:secrets` - the fields that are secret. One whose name ends in `key`, `secret`, `token` or `password`
      always is
    * `:saved` - the secrets that are kept already

  A secret is never put in the page once it is kept: its box says "Saved, not shown", and left empty it is
  not in the value at all, so the action keeps the old one.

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
  alias MishkaCommerce.Helpers.TypedNumber
  alias MishkaCommerceWeb.FieldTypes.Options
  alias MishkaCommerceWeb.UIAdapter
  alias MishkaGervaz.Helpers

  @problems "problems"

  @impl true
  def render(assigns, field) do
    options = Options.read(field, assigns.state)
    held = texts(assigns.value)

    typed =
      assigns.state.form.params |> Kernel.||(%{}) |> Map.get(to_string(field.name)) |> texts()

    problems = texts(held[@problems])

    keys =
      for key <- keys(options) do
        Map.merge(key, %{
          id: "#{assigns.id}-#{key.name}",
          input: "#{assigns.name}[#{key.name}]",
          value: shown_value(key, held, typed),
          saved: key.name in saved(options),
          problem: problems[key.name]
        })
      end

    assigns = assign(assigns, :keys, keys)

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
          required={key.required and not key.saved}
          description={key.help}
        >
          <.control key={key} disabled={@disabled} />
        </UIAdapter.field_wrapper>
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
      value={@key.value}
      saved={@key.saved}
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
    <span class="flex items-center gap-2">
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

  # A kept secret is in the record and stays there: only one typed just now is drawn again.
  defp shown_value(%{kind: :secret, name: name}, _held, typed), do: typed[name]

  defp shown_value(%{name: name, default: default}, held, _typed),
    do: Map.get(held, name, default)

  defp texts(%_struct{} = struct), do: struct |> Map.from_struct() |> texts()
  defp texts(%{} = map), do: Map.new(map, fn {key, value} -> {to_string(key), value} end)
  defp texts(_none), do: %{}

  defp saved(options), do: Enum.map(options[:saved] || [], &to_string/1)

  @doc "The controls the struct of `options` makes, in its order."
  @spec keys(keyword()) :: [map()]
  def keys(options) do
    struct = Keyword.fetch!(options, :struct)
    words = options[:words] || own_words(struct)
    secrets = Enum.map(options[:secrets] || [], &to_string/1)

    for %{kind: :field, name: name} = field <- struct.__fields__() do
      said = Map.get(words, name, %{})
      checks = checks(field)
      text = to_string(name)

      %{
        name: text,
        atom: name,
        kind: kind(field, checks, text in secrets or text =~ ~r/(key|secret|token|password)\z/),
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
    typed = texts(value)
    read = for key <- keys(options), do: {key, key |> read(typed[key.name])}
    values = for {key, {:ok, value}} <- read, not is_nil(value), do: {key.atom, value}
    kept = saved(options)

    unread = for {key, {:error, sentence}} <- read, into: %{}, do: {key.name, sentence}

    problems =
      options
      |> Keyword.fetch!(:struct)
      |> refused(Map.new(values), Enum.map(read, &elem(&1, 0)))
      |> Map.drop(
        for {%{kind: :secret} = key, _value} <- read,
            key.name in kept,
            is_nil(typed_text(typed[key.name])),
            do: key.name
      )
      |> Map.merge(unread)
      |> open(read, config[:keep_blank] == true)

    case problems do
      none when none == %{} ->
        Map.new(values, fn {name, value} -> {to_string(name), value} end)

      problems ->
        typed
        |> Map.take(Enum.map(read, fn {key, _value} -> key.name end))
        |> Map.put(@problems, problems)
    end
  end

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
    {:ok,
     value
     |> typed_text()
     |> to_string()
     |> String.split(["\r\n", "\n"], trim: true)
     |> Enum.map(&String.trim/1)}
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
    missing = Enum.filter(keys, &(&1.required and not is_map_key(values, &1.atom)))
    asked = Map.merge(values, Map.new(missing, &{&1.atom, blank(&1)}))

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
    do: gettext("{$most} characters at most.", most: Localized.number(most))

  defp sentence(:min_len, %{kind: kind, least: least}, _message) when kind in [:whole, :number],
    do: gettext("{$least} or more.", least: Localized.number(least))

  defp sentence(:min_len, %{least: least}, _message),
    do: gettext("{$least} characters at least.", least: Localized.number(least))

  defp sentence(action, _key, _message) when action in [:url, :https_url],
    do: gettext("A web address, such as https://example.com.")

  defp sentence(action, _key, _message) when action in [:email, :email_r],
    do: gettext("An email address, such as name@example.com.")

  defp sentence(:enum, _key, _message), do: gettext("Pick one of the list.")

  # A plugin's own validator writes for people. guarded_struct's own words name the field in code.
  defp sentence(action, key, message) when is_binary(message) do
    case action != :validator and String.contains?(message, "#{key.name} field") do
      true -> gettext("This does not look right. Check it and try again.")
      false -> message
    end
  end

  defp sentence(_action, _key, _message),
    do: gettext("This does not look right. Check it and try again.")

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
