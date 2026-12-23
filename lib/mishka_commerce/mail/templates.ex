# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Templates do
  @moduledoc """
  The words of a store's emails and their switches, with the site's translation, or the English, where the store wrote nothing
  (`MishkaCommerce.Mail.EmailTemplate`, `MishkaCommerce.Mail.Words`).

  `words/4` is what a buyer who reads in `language` gets, the first there is of:

    1. what the store wrote in it, or in a language it falls back to;
    2. what the page Translations has for it;
    3. the same two in the store's main language, unless the reader reads English;
    4. the English.

  It answers the language it found and its `source`, so the page can say whose text it is and that one is not written yet, and the email is laid out in the
  direction of what stands in it.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Error.Changes.InvalidAttribute
  alias MishkaCmsCore.Runtime.States.TranslationsState
  alias MishkaCommerce.Mail.{Braces, EmailTemplate, Kind, Words}
  alias MishkaCommerce.Store.Helpers.ShopLanguages

  @type words :: %{
          heading: String.t(),
          text: String.t(),
          language: String.t(),
          source: :own | :translations | :english
        }

  @doc "What the store changed, by the key of the email."
  @spec all(String.t()) :: %{String.t() => struct()}
  def all(site_id),
    do: EmailTemplate |> Ash.read!(as_system(site_id)) |> Map.new(&{&1.email, &1})

  @doc "What the store changed of one email, nil for nothing."
  @spec of(String.t(), String.t()) :: struct() | nil
  def of(email, site_id) do
    EmailTemplate
    |> Ash.Query.filter(email == ^email)
    |> Ash.read_one!(as_system(site_id))
  end

  defp as_system(site_id), do: [tenant: site_id, authorize?: false]

  @doc "Whether the email goes in the store."
  @spec on?(Kind.t(), struct() | nil) :: boolean()
  def on?(%{on: on}, template) when is_nil(template) or is_nil(template.on), do: on
  def on?(_kind, %{on: on}), do: on

  @doc "The words a buyer who reads in `language` gets."
  @spec words(Kind.t(), struct() | nil, String.t(), String.t()) :: words()
  def words(kind, template, language, site_id) do
    [main | _others] = shown = ShopLanguages.shown(site_id)
    chain = for code <- TranslationsState.chain(site_id, language), code in shown, do: code
    english? = match?("en" <> _region, language)
    stand_in = if english?, do: [["en"]], else: [[main], ["en"]]

    Enum.find_value([chain | stand_in], &found(kind, template, &1, site_id)) ||
      said(kind, if(english?, do: language, else: "en"), :english)
  end

  @doc "The words a buyer gets when they are there in exactly `language`; nil when it is not written."
  @spec written(Kind.t(), struct() | nil, String.t(), String.t()) :: words() | nil
  def written(kind, template, language, site_id) do
    case words(kind, template, language, site_id) do
      %{language: ^language} = words -> words
      _of_another -> nil
    end
  end

  defp found(_kind, _template, [], _site_id), do: nil

  defp found(kind, template, [asked | _falls_back] = codes, site_id) do
    case Enum.find_value(codes, &own(template, &1)) do
      nil -> kind |> Words.translated(asked, site_id) |> said(asked, :translations)
      %{language: language} = own -> said(own, language, :own)
    end
  end

  defp said(nil, _language, _source), do: nil

  defp said(%{heading: heading, text: text}, language, source),
    do: %{heading: heading, text: text, language: language, source: source}

  defp own(nil, _language), do: nil

  defp own(%{texts: texts}, language) do
    texts |> Enum.map(&shape/1) |> Enum.find(&(&1.language == language))
  end

  defp shape(%{"language" => language, "heading" => heading, "text" => text}),
    do: %{language: language, heading: heading, text: text}

  defp shape(%{language: language, heading: heading, text: text}),
    do: %{language: language, heading: heading, text: text}

  @doc "Switches the email `key` for the store of `opts`, as their actor."
  @spec switch(String.t(), boolean(), keyword()) :: {:ok, struct()} | {:error, term()}
  def switch(key, on?, opts),
    do: change(key, opts, &MishkaCommerce.switch_email(&1, %{on: on?}, opts))

  @doc "Writes the words of one language, `%{language:, heading:, text:}`, and the `code:` when it is given."
  @spec write(String.t(), map(), keyword()) :: {:ok, struct()} | {:error, term()}
  def write(key, %{language: language} = words, opts) do
    with {:ok, kind} <- kind(key, opts),
         :ok <- checked(kind, words, opts[:tenant]) do
      change(key, opts, fn template ->
        texts = without(template, language) ++ [Map.take(words, [:language, :heading, :text])]
        given = words |> Map.take([:code]) |> Map.put(:texts, texts)
        MishkaCommerce.write_email(template, given, opts)
      end)
    end
  end

  @doc "Takes the words of the store in `language` away."
  @spec reset(String.t(), String.t(), keyword()) :: {:ok, struct()} | {:error, term()}
  def reset(key, language, opts) do
    change(key, opts, fn template ->
      MishkaCommerce.reset_email(template, %{texts: without(template, language)}, opts)
    end)
  end

  @doc "What a store had written of an email, for `put_back/3`."
  @spec kept(struct() | nil) :: %{texts: [map()], code: String.t() | nil}
  def kept(nil), do: %{texts: [], code: nil}
  def kept(%{texts: texts, code: code}), do: %{texts: Enum.map(texts, &shape/1), code: code}

  @doc "Writes back what `kept/1` answered, for an Undo."
  @spec put_back(String.t(), map(), keyword()) :: {:ok, struct()} | {:error, term()}
  def put_back(key, %{texts: _texts, code: _code} = kept, opts),
    do: change(key, opts, &MishkaCommerce.write_email(&1, kept, opts))

  defp kind(key, opts) do
    case Kind.fetch(key, opts[:tenant]) do
      {:ok, kind} -> {:ok, kind}
      :error -> {:error, Ash.Error.Query.NotFound.exception(resource: EmailTemplate)}
    end
  end

  defp change(key, opts, fun) do
    Ash.transact(EmailTemplate, fn ->
      with {:ok, template} <- MishkaCommerce.open_email(%{email: key}, opts), do: fun.(template)
    end)
  end

  defp without(%{texts: texts}, language),
    do: texts |> Enum.map(&shape/1) |> Enum.reject(&(&1.language == language))

  @doc "Whether each word in braces is one the email knows: `:ok`, or the error on the field that has another."
  @spec checked(Kind.t(), map(), String.t()) :: :ok | {:error, Exception.t()}
  def checked(kind, words, site_id) do
    known = Braces.known(kind, site_id)

    Enum.find_value([:heading, :text], :ok, fn field ->
      case Braces.check(words[field] || "", known) do
        :ok ->
          nil

        {:error, wrong} ->
          {:error,
           InvalidAttribute.exception(
             field: field,
             message:
               dgettext_noop(
                 "errors",
                 "%{wrong} is not a word this email knows. Write one of these, or no braces: %{known}."
               ),
             vars: [wrong: wrong, known: Enum.map_join(known, ", ", &"{#{&1}}")]
           )}
      end
    end)
  end
end
