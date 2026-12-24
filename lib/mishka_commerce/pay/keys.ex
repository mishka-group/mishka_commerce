# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.Keys do
  @moduledoc """
  One set of a provider's keys, as its form asks for them (`MishkaCommerce.Pay.Connection`): the fields of
  `MishkaPay.Credentials` a person pastes. The names are mishka_pay's, whatever a provider calls them; its own
  words are shown (`words/1`), PayPal's client id for `:publishable_key`.

  A provider that asks for more brings a struct of its own (`:keys` of `MishkaCommerce.Plugin.PayWay`). What it
  has beyond these three goes to the provider under `:extra`.

  Each is one line, with no space in it. No field of such a struct is enforced: an empty box keeps the saved key.

  The publishable key is made to be seen in a browser, so it is no secret.
  """

  use GuardedStruct
  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Plugin.PayWay
  alias MishkaPay.Provider

  @names [:secret_key, :publishable_key, :webhook_secret]

  guardedstruct do
    field :secret_key, String.t(),
      derives: "sanitize(trim) validate(string, max_len=500, regex=^\\S*$)"

    field :publishable_key, String.t(),
      derives: "sanitize(trim) validate(string, max_len=200, regex=^\\S*$)"

    field :webhook_secret, String.t(),
      derives: "sanitize(trim) validate(string, max_len=500, regex=^\\S*$)"
  end

  @doc "The rule of a connection's `provider`: one mishka_pay has installed."
  @spec installed(atom(), term()) :: {:ok, atom(), String.t()} | {:error, atom(), String.t()}
  def installed(field, provider) do
    if module_of(provider),
      do: {:ok, field, provider},
      else: {:error, field, dgettext("errors", "This provider is not installed.")}
  end

  @doc """
  Who is behind the provider `id`, offered or not, or nil when nobody installed it. Looked for in
  `MishkaPay.Provider.all/0`, since mishka_pay 0.0.4 cannot be asked for one.
  """
  @spec module_of(term()) :: module() | nil
  def module_of(id), do: Enum.find(Provider.all(), &(&1.id() == id))

  @doc "The field that is no secret (`MishkaCommerce.Helpers.Secret.names/1`)."
  @spec not_secret() :: [atom()]
  def not_secret, do: [:publishable_key]

  @doc "Whose fields the keys of `provider` are: these ones, unless a plugin brings a struct of its own."
  @spec struct_of(String.t() | nil) :: module()
  def struct_of(provider), do: PayWay.keys_struct(provider) || __MODULE__

  @doc "What a person reads at each field of `provider`: the provider's own words where it has some."
  @spec words(String.t() | nil) :: %{atom() => map()}
  def words(provider) do
    for field <- asked(provider), into: usual() do
      {field.key, %{label: field.label, help: field.help}}
    end
  end

  defp usual do
    %{
      secret_key: %{
        label: gettext("Secret key"),
        help: gettext("From the developer page of your provider.")
      },
      publishable_key: %{
        label: gettext("Publishable key"),
        help: gettext("From the same page. It may be seen by anybody.")
      },
      webhook_secret: %{
        label: gettext("Webhook secret"),
        help: gettext("Your provider gives it when you add the address below there.")
      }
    }
  end

  @doc "Whether `provider` needs keys at all: a payment made by hand has none."
  @spec needed?(String.t()) :: boolean()
  def needed?(provider) do
    module = module_of(provider)
    not says_fields?(module) or module.credential_fields() != []
  end

  @doc "Whether a person of the store settles what `provider` opens, as the provider itself says."
  @spec by_hand?(String.t()) :: boolean()
  def by_hand?(provider), do: match?({:ok, _provider}, Provider.capable(provider, :by_hand))

  @doc "The attribute of a connection that holds a set of keys."
  @spec attribute(:test | :live) :: :test_keys | :live_keys
  def attribute(:test), do: :test_keys
  def attribute(:live), do: :live_keys

  @doc """
  The set a value of field `name` belongs to by the way it is written, or nil when it does not say
  (`MishkaPay.Credentials.Field.mode_of/2`, which mishka_pay 0.0.4 does not have).
  """
  @spec key_set_of(String.t(), String.t(), term()) :: :test | :live | nil
  def key_set_of(provider, name, value) do
    case Enum.find(asked(provider), &(to_string(&1.key) == name)) do
      %module{} = field -> module.mode_of(field, value)
      nil -> nil
    end
  end

  @doc "The keys as `MishkaPay.Credentials` takes them, from opened values by their names."
  @spec to_pay(%{String.t() => String.t()}) :: map()
  def to_pay(values) do
    {own, extra} = Map.split(values, Enum.map(@names, &to_string/1))
    keys = for name <- @names, value = own[to_string(name)], into: %{}, do: {name, value}
    if extra == %{}, do: keys, else: Map.put(keys, :extra, extra)
  end

  defp asked(provider) do
    module = module_of(provider)
    if says_fields?(module), do: module.credential_fields(), else: []
  end

  defp says_fields?(nil), do: false

  defp says_fields?(module),
    do: Code.ensure_loaded?(module) and function_exported?(module, :credential_fields, 0)
end
