# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Buyers do
  @moduledoc """
  What the rest of Commerce asks about a store's customers: who an order is for, whether they may buy, what
  they have, and whether they may be written to.

  ## Who an order is for

  `enter/3` gives the customer of a checkout. A signed-in buyer whose email is proven gets their own
  (`open_account/2`). Anybody else gets the customer of the email they typed, made when the store has none.
  **It opens nothing for them**: the row may be somebody else's, so a checkout never shows its name, addresses
  or credit, and never writes what was typed over what is there.

  ## An account takes its customer over

  `open_account/2` links the account of the site to the customer of its email, and only when the account's
  email is confirmed, read from the database at that moment. The page of a buyer's account calls it before its
  first `my_…` read. An unproven one gets `{:error, :email_not_confirmed}` and no more, whether or not the
  store knows the address.

  When the account proves another address later, its customer's email follows, unless another customer has it.

  ## Whose rows

  After a merge the old row stays with the old email on it. Whoever erases a person, or gathers what the store
  has of them, takes every id of `ids/1`.

  A checkout with that old email finds the customer who stayed.

  ## Telemetry

  Counts with the store and no word of whose it was:

    * `[:mishka_cms, :commerce_buyers, :entered]`: a checkout's customer, `%{site_id:, new: true | false}`;
    * `[:mishka_cms, :commerce_buyers, :claimed]`: an account took a guest's row over, `%{site_id:}`;
    * `[:mishka_cms, :commerce_buyers, :credit]`: a line of store credit, `%{site_id:, kind:}`;
    * `[:mishka_cms, :commerce_buyers, :consent]`: an answer, `%{site_id:, kind:, agreed:}`;
    * `[:mishka_cms, :commerce_buyers, :respelled]`: emails written as they are kept now (`MishkaCommerce.Buyers.Spellings`);
    * `[:mishka_cms, :commerce_buyers, :merged]`: two became one, `%{site_id:}`. It is counted inside the
      merge, which may still be rolled back.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias Ash.Changeset
  alias MishkaCmsCore.Accounts.User
  alias MishkaCommerce.Buyers.{Address, Consent, Customer, Helpers, StoreCredit}

  @typed [:name, :local_name, :phone, :language]

  @doc """
  The customer an order is for. `typed` is what the checkout was given, with the `:email`; `user` the
  signed-in account, or nil.

      {:ok, customer} = Buyers.enter(%{email: "mara@example.com", name: "Mara"}, site_id, nil)
  """
  @spec enter(map(), String.t(), struct() | nil) :: {:ok, struct()} | {:error, term()}
  def enter(typed, site_id, user \\ nil) when is_map(typed) and is_binary(site_id) do
    case open_account(user, site_id) do
      {:ok, customer} -> {:ok, customer}
      {:error, _guest} -> typed(typed, site_id)
    end
  end

  defp typed(typed, site_id) do
    email = Helpers.email(typed[:email])

    case by_email(email, site_id) || moved(email, site_id) do
      nil -> made(typed |> Map.take(@typed) |> Map.put(:email, email), site_id)
      customer -> entered(customer, false)
    end
  end

  defp made(facts, site_id) do
    made =
      Customer
      |> Changeset.for_create(:system_enter, facts, tenant: site_id, authorize?: false)
      |> Ash.create()

    with {:ok, customer} <- made, do: entered(customer, true)
  end

  defp entered(customer, new?) do
    Helpers.count(:entered, customer.site_id, %{new: new?})
    {:ok, customer}
  end

  @doc "The customer of the store with this email, or the one who stayed of a merge, or nil."
  @spec with_email(String.Chars.t() | nil, String.t()) :: struct() | nil
  def with_email(email, site_id) do
    email = Helpers.email(email)
    by_email(email, site_id) || (email && moved(email, site_id))
  end

  defp by_email(nil, _site_id), do: nil

  defp by_email(email, site_id) do
    Customer
    |> Ash.Query.for_read(:list, %{}, tenant: site_id, authorize?: false)
    |> Ash.Query.filter(email_is == ^email and is_nil(erased_at))
    |> Ash.read_one!()
  end

  defp moved(nil, _site_id), do: nil

  defp moved(email, site_id) do
    Customer
    |> Ash.Query.filter(email_is == ^email and is_nil(erased_at) and not is_nil(merged_into_id))
    |> Ash.Query.sort(updated_at: :desc)
    |> Ash.Query.limit(1)
    |> Ash.Query.load(:merged_into)
    |> Ash.read_one!(tenant: site_id, authorize?: false)
    |> case do
      %{merged_into: %Customer{erased_at: nil} = kept} -> kept
      _none -> nil
    end
  end

  @doc """
  The customer of a signed-in account, once its email is proven: the one it has, else the guest's of that
  email, else a new one. The account is read again, so what an old session says counts for nothing.
  """
  @spec open_account(struct() | nil, String.t()) ::
          {:ok, struct()} | {:error, :no_account | :email_not_confirmed | :email_taken | term()}
  def open_account(%User{id: id}, site_id) when is_binary(site_id) do
    case Ash.get(User, id, action: :read, authorize?: false, not_found_error?: false, tenant: nil) do
      {:ok, %User{site_id: home} = user} when home in [nil, site_id] -> proven(user, site_id)
      _elsewhere -> {:error, :no_account}
    end
  end

  def open_account(_nobody, _site_id), do: {:error, :no_account}

  defp proven(%{confirmed_at: nil}, _site_id), do: {:error, :email_not_confirmed}

  defp proven(%{id: user_id} = user, site_id) do
    email = Helpers.email(user.email)

    case of_user(user_id, site_id) do
      nil -> claim(by_email(email, site_id), user, email, site_id)
      customer -> followed(customer, email, site_id)
    end
  end

  defp of_user(user_id, site_id) do
    Customer
    |> Ash.Query.filter(user_id == ^user_id and is_nil(erased_at))
    |> Ash.read_one!(tenant: site_id, authorize?: false)
  end

  defp followed(%{email: email} = customer, email, _site_id), do: {:ok, customer}

  defp followed(customer, email, site_id) do
    case by_email(email, site_id) do
      nil -> update(customer, :system_new_email, %{email: email})
      _another -> {:ok, customer}
    end
  end

  defp claim(nil, user, email, site_id) do
    facts = %{email: email, name: user.name, user_id: user.id}

    with {:ok, customer} <- made(facts, site_id) do
      case customer do
        %{user_id: id} when id == user.id -> {:ok, customer}
        _made_meanwhile -> claim(customer, user, email, site_id)
      end
    end
  end

  defp claim(%{user_id: nil} = guest, user, _email, _site_id) do
    with {:ok, customer} <- update(guest, :system_claim, %{user_id: user.id}) do
      Helpers.count(:claimed, customer.site_id)
      {:ok, customer}
    end
  end

  defp claim(_somebody_elses, _user, _email, _site_id), do: {:error, :email_taken}

  defp update(%{site_id: site_id} = customer, action, facts) do
    customer
    |> Changeset.for_update(action, facts, tenant: site_id, authorize?: false)
    |> Ash.update()
  end

  @doc """
  Whether the checkout refuses this order: the store blocked the customer of the `:email`, or one who lives at
  the `:address` (its `line1`, `postcode` and `country`). The buyer is told the order cannot be taken, and not
  why.
  """
  @spec blocked?(map(), String.t()) :: boolean()
  def blocked?(order, site_id) do
    order[:email] |> Helpers.spellings() |> Enum.any?(&blocked_as?(&1, site_id)) or
      blocked_at?(order[:address], site_id)
  end

  defp blocked_as?(email, site_id),
    do: match?(%{blocked: true}, by_email(email, site_id) || moved(email, site_id))

  defp blocked_at?(%{line1: line1, country: country} = address, site_id)
       when is_binary(line1) and is_binary(country) do
    line1 = line1 |> Helpers.tag() |> String.downcase()
    postcode = address |> Map.get(:postcode) |> to_string() |> Helpers.tag() |> String.upcase()

    Address
    |> Ash.Query.filter(
      stands_at(line1: ^line1, postcode: ^postcode) and country == ^country and
        customer.is_blocked
    )
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  defp blocked_at?(_no_address, _site_id), do: false

  @doc "The store credit a customer has now. Nothing is an amount of zero."
  @spec credit(struct()) :: Money.t()
  def credit(%Customer{id: id, site_id: site_id}), do: Helpers.balance(id, site_id)

  @doc """
  Pays `amount` of the order `order_id` with the customer's store credit, once for each order. Inside the
  caller's transaction, it is taken back with it. What the customer does not have is refused.
  """
  @spec spend_credit(struct(), Money.t(), String.t()) :: {:ok, struct()} | {:error, term()}
  def spend_credit(%Customer{} = customer, amount, order_id),
    do: line(customer, :system_spend, %{amount: amount, order_id: order_id})

  @doc "Keeps the refund `refund_id` as store credit, once for each refund."
  @spec refund_as_credit(struct(), Money.t(), String.t(), String.t() | nil) ::
          {:ok, struct()} | {:error, term()}
  def refund_as_credit(%Customer{} = customer, amount, refund_id, order_id \\ nil),
    do:
      line(customer, :system_refund, %{amount: amount, refund_id: refund_id, order_id: order_id})

  @doc """
  Gives the store credit back that the order `order_id` was paid with, once for each order: to who has the customer now, and less
  what a refund of the order returned as credit already. Inside the caller's transaction. The answer is the line, or nil when there
  is nothing to give, or nobody any more, since they were erased.

  Credit in a currency the store no longer has has no balance to go back to, and nobody but a person says what it is worth now:
  `{:by_hand, money}` says how much it was, so whoever asked can tell them.
  """
  @spec return_credit(String.t(), String.t()) ::
          {:ok, struct() | nil} | {:by_hand, Money.t()} | {:error, term()}
  def return_credit(order_id, site_id) do
    lines =
      StoreCredit
      |> Ash.Query.filter(order_id == ^order_id and kind in [:spent, :refund])
      |> Ash.read!(tenant: site_id, authorize?: false)

    with %{} = spent <- Enum.find(lines, &(&1.kind == :spent)),
         %Money{} = kept <- kept(lines),
         %Customer{erased_at: nil} = customer <- stayed(spent.customer_id, site_id) do
      if credit(customer).currency == kept.currency,
        do: refund_as_credit(customer, kept, order_id, order_id),
        else: {:by_hand, kept}
    else
      _nothing_to_give -> {:ok, nil}
    end
  end

  defp kept(lines) do
    kept = lines |> Enum.map(& &1.amount) |> Enum.reduce(&Money.add!/2) |> Money.negate!()
    if Money.positive?(kept), do: kept
  end

  defp stayed(id, site_id) do
    case Ash.get!(Customer, id, tenant: site_id, authorize?: false, not_found_error?: false) do
      %{merged_into_id: "" <> _ = kept} -> stayed(kept, site_id)
      customer -> customer
    end
  end

  defp line(%{id: id, site_id: site_id}, action, facts) do
    StoreCredit
    |> Changeset.for_create(action, Map.put(facts, :customer_id, id),
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end

  @doc "Whether the customer said yes to this kind of news (`:email`, `:sms`) and did not take it back."
  @spec agreed?(struct(), :email | :sms) :: boolean()
  def agreed?(%Customer{id: id, site_id: site_id}, kind) do
    Consent
    |> Ash.Query.filter(
      customer_id == ^id and kind == ^kind and agreed and is_nil(customer.erased_at) and
        is_nil(customer.merged_into_id)
    )
    |> Ash.exists?(tenant: site_id, authorize?: false)
  end

  @doc """
  Writes down a yes of a checkout, a link or a file: `source`, and the words that were shown. The words are
  kept as the proof, so they are the very ones the buyer read.
  """
  @spec agree(struct(), :email | :sms, atom(), String.t()) :: {:ok, struct()} | {:error, term()}
  def agree(%Customer{id: id, site_id: site_id}, kind, source, text_shown) do
    Consent
    |> Changeset.for_create(
      :system_give,
      %{customer_id: id, kind: kind, source: source, text_shown: text_shown},
      tenant: site_id,
      authorize?: false
    )
    |> Ash.create()
  end

  @doc "Every id this person has in the store: the customer's, and those of the ones merged into them."
  @spec ids(struct()) :: [String.t()]
  def ids(%Customer{id: id, site_id: site_id}) do
    merged =
      Customer
      |> Ash.Query.for_read(:merged_with, %{id: id}, tenant: site_id, authorize?: false)
      |> Ash.Query.select([:id])
      |> Ash.read!()

    [id | Enum.map(merged, & &1.id)]
  end

  @doc """
  The numbers above the list of customers, of the store `actor` looks at, or of every store for a master on
  All stores: how many there are, how many came in the last 30 days, and how many take emails. One query.
  """
  @spec numbers(map()) :: %{all: integer(), new: integer(), mail: integer()}
  def numbers(%{site_id: site_id} = actor) do
    action = if site_id, do: :list, else: :master_list
    since = DateTime.add(DateTime.utc_now(), -30, :day)

    Customer
    |> Ash.Query.for_read(action, %{}, actor: actor, tenant: site_id)
    |> Ash.aggregate!([
      {:all, :count},
      {:new, :count, query: Ash.Query.filter(Customer, inserted_at >= ^since)},
      {:mail, :count, query: Ash.Query.filter(Customer, takes_emails)}
    ])
  end
end
