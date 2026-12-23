# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Test.Buyers do
  @moduledoc """
  The buyers' verbs for a test that is a pipe (`MishkaCommerce.Test.World`):

      import MishkaCommerce.Test.Buyers

      world()
      |> store(:kiln)
      |> customer(:mara, tags: ["wholesale"], address: %{city: "Portland", country: "US"})
      |> credit(:mara, "18.00")
      |> agrees(:mara)
      |> account(:mara_signed_in, email: :mara)

  A customer is kept under their name and has an email no other test uses, unless the facts give one.
  `account/3` makes a person who signs in on the shop and goes on as them; `signs_in/2` opens the customer of
  the current person as the shop does (`MishkaCommerce.Buyers.open_account/2`).
  """

  import MishkaCommerce.Test.Factory
  import MishkaCommerce.Test.World

  alias MishkaCmsCore.Accounts.User
  alias MishkaCmsCore.Test.Factory, as: Core
  alias MishkaCommerce.Buyers
  alias MishkaCommerce.Buyers.{Address, Consent, Customer, CustomerNote}
  alias MishkaCommerce.Test.{Catalogue, World}

  @doc """
  A customer of the current store. `facts` are the action's own fields, and three short ways: `address:`, a map
  that becomes their first address; `note:`, a note of the staff's; `credit:`, an amount given by hand.
  """
  @spec customer(World.t(), atom(), keyword()) :: World.t()
  def customer(world, name, facts \\ []) do
    {more, facts} = Keyword.split(facts, [:address, :note, :credit, :tags])
    word = name |> to_string() |> String.replace("_", " ") |> String.capitalize()
    known = %{name: word, email: Core.unique_email(to_string(name))}

    world
    |> thing(name, create!(world, Customer, Map.merge(known, Map.new(facts))))
    |> with_tags(name, more[:tags] || [])
    |> with_address(name, more[:address])
    |> with_note(name, more[:note])
    |> with_credit(name, more[:credit])
    |> refresh(name)
  end

  defp with_tags(world, name, tags) do
    Enum.reduce(tags, world, fn tag, world ->
      thing(world, name, MishkaCommerce.tag_customer!(thing(world, name), tag, system(world)))
    end)
  end

  defp with_address(world, _name, nil), do: world
  defp with_address(world, name, facts), do: address(world, name, facts)

  defp with_note(world, _name, nil), do: world

  defp with_note(world, name, text) do
    create!(world, CustomerNote, %{customer_id: thing(world, name).id, text: text})
    world
  end

  defp with_credit(world, _name, nil), do: world
  defp with_credit(world, name, amount), do: credit(world, name, amount)

  @doc "One more address of the customer kept under `name`, in Portland unless `facts` say another."
  @spec address(World.t(), atom(), map()) :: World.t()
  def address(world, name, facts \\ %{}) do
    known = %{line1: "1 Kiln Lane", city: "Portland", postcode: "97201", country: "US"}
    create!(world, Address, Map.merge(Map.put(known, :customer_id, thing(world, name).id), facts))
    world
  end

  @doc "Store credit for a customer, as a refund gives it: an amount as `MishkaCommerce.Test.Catalogue.money_of/2` takes it."
  @spec credit(World.t(), atom(), Money.t() | String.t() | pos_integer()) :: World.t()
  def credit(world, name, amount) do
    amount = Catalogue.money_of(world, amount)
    {:ok, _line} = Buyers.refund_as_credit(thing(world, name), amount, Ash.UUID.generate())
    world
  end

  @doc "The customer says yes to news at the checkout."
  @spec agrees(World.t(), atom(), :email | :sms) :: World.t()
  def agrees(world, name, kind \\ :email) do
    {:ok, _yes} = Buyers.agree(thing(world, name), kind, :checkout, "Send me news by email")
    world
  end

  @doc """
  Goes on as a person with an account of the site and no permission, made the first time. `email:` is an
  address, or the name of a customer whose address it is; `proven: false` leaves it unconfirmed.
  """
  @spec account(World.t(), atom(), keyword()) :: World.t()
  def account(%World{people: people, here: here} = world, name, facts \\ []) do
    if is_map_key(people, {here, name}),
      do: %{world | me: name},
      else: %{world | me: name, people: Map.put(people, {here, name}, user(world, facts))}
  end

  defp user(world, facts) do
    email =
      case facts[:email] do
        nil -> Core.unique_email("account")
        name when is_atom(name) -> thing(world, name).email
        email -> email
      end

    confirmed = if Keyword.get(facts, :proven, true), do: DateTime.utc_now()

    user =
      Ash.Seed.seed!(User, %{email: email, site_id: site_id(world), confirmed_at: confirmed})

    %{user | permissions: []}
  end

  @doc "The current person opens their account on the shop. Their customer is kept under `name`."
  @spec signs_in(World.t(), atom()) :: World.t()
  def signs_in(world, name) do
    act(world, "opens their account", &Buyers.open_account(person(&1), site_id(&1)), keep: name)
  end

  @doc "The answer a customer gave about this kind of news, or nil."
  @spec answer_of(World.t(), atom(), :email | :sms) :: struct() | nil
  def answer_of(world, name, kind \\ :email) do
    Consent
    |> Ash.read!(system(world))
    |> Enum.find(&(&1.customer_id == thing(world, name).id and &1.kind == kind))
  end

  @doc "What a customer's row says of them now, with these fields loaded: `known(world, :mara, [:city])`."
  @spec known(World.t(), atom(), [atom()]) :: struct()
  def known(world, name, load \\ []),
    do: Ash.reload!(thing(world, name), [load: load] ++ system(world))

  defp system(world), do: [tenant: site_id(world), authorize?: false]
end
