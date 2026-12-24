# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.SealSecretsTest do
  use ExUnit.Case, async: true

  alias Ash.Changeset
  alias MishkaCommerce.EventLog
  alias MishkaCommerce.Helpers.Secret
  alias MishkaCommerce.Samples.{Connection, Settings}

  defmodule Declared do
    use GuardedStruct

    guardedstruct do
      field :merchant_code, String.t()
      field :publishable_key, String.t()
      field :keyword, String.t()
      field :max_tokens, integer()
      field :webhook_token_live, String.t()
    end

    def secrets, do: [:merchant_code]
    def not_secret, do: [:publishable_key]
  end

  @settings %{"url" => "https://a.test", "api_key" => "one", "signing_secret" => "sign"}

  defp row! do
    Connection
    |> Changeset.for_create(:create, %{name: "Bank", token: "tok", settings: @settings})
    |> Ash.create!()
  end

  defp save(row, params), do: row |> Changeset.for_update(:update, params) |> Ash.update()
  defp save!(row, params), do: row |> save(params) |> elem(1)
  defp now(%{id: id}), do: Ash.get!(Connection, id)

  defp secrets(row) do
    held = now(row)

    for name <- ["api_key", "signing_secret"],
        {:ok, text} <- [Secret.open(held.settings[name], at(:settings, name))],
        into: %{token: opened(held.token)},
        do: {name, text}
  end

  defp at(attribute, name \\ nil), do: Secret.place({Connection, nil}, attribute, name)

  defp opened(sealed) do
    case Secret.open(sealed, at(:token)) do
      {:ok, text} -> text
      none -> none
    end
  end

  test "the struct says which fields are secret, by their names and by its own word" do
    assert Secret.names(Declared) == ["merchant_code", "webhook_token_live"]
    assert Secret.names(Settings) == ["api_key", "signing_secret"]
  end

  test "a new record holds only what is sealed" do
    row = row!()
    assert secrets(row) == %{:token => "tok", "api_key" => "one", "signing_secret" => "sign"}
    refute inspect(now(row).settings, limit: :infinity) =~ "sign\""
  end

  test "a key changed in one tab stays when another tab saves something else" do
    row = row!()
    save!(row, %{token: "new", settings: %{@settings | "api_key" => "two"}})

    assert {:ok, saved} = save(row, %{settings: %{"url" => "https://b.test"}})
    assert saved.settings["url"] == "https://b.test"
    assert secrets(row) == %{:token => "new", "api_key" => "two", "signing_secret" => "sign"}
  end

  test "a key removed in one tab does not come back with a save of another" do
    row = row!()
    save!(row, %{settings: %{"url" => "https://a.test", "signing_secret" => nil}})
    row |> now() |> Changeset.for_update(:forget_token, %{}) |> Ash.update!()

    assert {:ok, _saved} = save(row, %{token: nil, settings: %{"url" => "https://b.test"}})
    assert secrets(row) == %{:token => :none, "api_key" => "one"}
  end

  test "an update of something else, an empty map and an empty text leave the secrets alone" do
    row = row!()

    for params <- [
          %{name: "Other"},
          %{settings: nil},
          %{settings: %{"api_key" => ""}},
          %{token: ""}
        ] do
      assert {:ok, _saved} = save(row, params)
      assert secrets(row) == %{:token => "tok", "api_key" => "one", "signing_secret" => "sign"}
    end
  end

  test "what was read may be written back, and is not sealed twice" do
    row = row!()
    assert {:ok, _saved} = save(row, %{settings: Map.put(now(row).settings, "days", 9)})
    assert %{"api_key" => "one"} = secrets(row)
  end

  test "atom keys are the same names" do
    row = row!()
    assert {:ok, _saved} = save(row, %{settings: %{api_key: "two"}})
    assert %{"api_key" => "two"} = secrets(row)
    assert Enum.all?(now(row).settings, fn {name, _value} -> is_binary(name) end)
  end

  test "a plain secret that is left refuses the save, wherever it hides" do
    row = row!()
    hidden = Secret.new("hush")

    for settings <- [
          %{"url" => hidden},
          %{"unknown" => hidden},
          %{"password" => "hush"},
          %{"more" => %{"token" => "hush"}},
          %{"tags" => ["a", hidden]},
          %{"tags" => [%{"api_key" => "hush"}]},
          %{"api_key" => ["hush"]},
          %{"api_key" => %{"a" => "hush"}},
          %{"api_key" => 42}
        ] do
      assert {:error, error} = save(row, %{settings: settings})
      message = Exception.message(error)
      assert message =~ "could not be sealed"
      refute message =~ "hush"
      assert %{"api_key" => "one"} = secrets(row)
    end
  end

  test "a sealed text opens in the store and the field it was sealed for, and nowhere else" do
    sealed = Secret.seal("one", at(:token))
    assert Secret.open(sealed, at(:token)) == {:ok, "one"}

    for other <- [
          at(:settings, "api_key"),
          Secret.place({Connection, Ash.UUID.generate()}, :token),
          Secret.place({MishkaCommerce.Extend.Webhook, nil}, :token)
        ] do
      assert Secret.open(sealed, other) == :unreadable
      assert Secret.kept(sealed, other) == :unreadable
    end
  end

  test "the sealed text of another field is a text somebody typed, and hands them nothing" do
    row = now(row!())
    assert {:ok, _saved} = save(row, %{token: row.settings["api_key"]})
    assert %{token: typed} = secrets(row)
    assert typed == row.settings["api_key"]
    refute typed == "one"
  end

  test "one from before places were named is read, and sealed for its place with the next save" do
    row = row!()
    old = MishkaCmsCore.Settings.seal("one", "mishka_commerce secret")
    settings = Map.put(now(row).settings, "api_key", old)
    Ash.Seed.update!(now(row), %{settings: settings})
    assert %{"api_key" => "one"} = secrets(row)

    assert {:ok, _saved} = save(row, %{settings: %{"days" => 9}})
    assert %{"api_key" => "one"} = secrets(row)

    assert MishkaCmsCore.Settings.open(now(row).settings["api_key"], "mishka_commerce secret") ==
             nil
  end

  test "a secret sealed under another key of the server is said, and never saved over" do
    row = row!()
    lost = Phoenix.Token.encrypt(String.duplicate("another", 10), "mishka_commerce secret", "one")

    row
    |> now()
    |> Changeset.for_update(:update, %{})
    |> Changeset.force_change_attribute(:settings, %{"api_key" => lost})
    |> then(&Ash.DataLayer.update(Connection, &1))

    assert Secret.kept(now(row).settings["api_key"], at(:settings, "api_key")) == :unreadable
    assert {:ok, saved} = save(row, %{settings: %{"url" => "https://b.test"}})
    assert saved.settings == %{"url" => "https://b.test", "api_key" => lost}
  end

  test "a bulk update seals too, and one that would skip the change is refused" do
    row = row!()

    update =
      &Ash.bulk_update([now(row)], :update, %{token: "bulk"}, strategy: &1, return_errors?: true)

    assert %{status: :error} = update.(:atomic)
    assert %{token: "tok"} = secrets(row)
    assert %{status: :success} = update.(:stream)
    assert %{token: "bulk"} = secrets(row)
  end

  test "an upsert is refused: it cannot know the secrets of the row it lands on" do
    assert {:error, error} =
             Connection
             |> Changeset.for_create(:create, %{name: "Bank", token: "hush"}, upsert?: true)
             |> Ash.create()

    assert Exception.message(error) =~ "could not be sealed"
  end

  test "an event holds no sensitive attribute, neither one that was sent nor one the action set" do
    event =
      Changeset.for_create(EventLog, :create, %{
        resource: Connection,
        data: %{"name" => "Bank", "token" => "hush"},
        changed_attributes: %{token: "hush", settings: %{"api_key" => "hush"}, name: "Bank"}
      })

    refute inspect(event.attributes, limit: :infinity) =~ "hush"
    assert %{name: "Bank", token: nil} = Changeset.get_attribute(event, :changed_attributes)
  end
end
