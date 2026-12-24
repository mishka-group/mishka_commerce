# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Plugin.Carrier do
  @moduledoc """
  A courier that says itself what a parcel costs, for each cart. A store that asks for it
  (`MishkaCommerce.Delivery.key/1`) shows the answers beside its own rates, in the zones it delivers to.

      defmodule MyShop.FastPost do
        use MishkaCommerce.Plugin.Carrier,
          key: "my_shop.fast_post",
          label: "Fast Post",
          summary: "Parcels in the whole country."

        @impl true
        def state(site_id), do: :on

        @impl true
        def rates(%{postcode: nil}), do: {:needs, :postcode}

        def rates(request) do
          {:ok, [%{service: "next_day", name: "Fast Post", takes: "1 day", price: Amount.of(request.currency, 9), ref: "q_81"}]}
        end
      end

  `MishkaCommerce.Test.CarrierCase` proves one, against an answer it is given and never a real account.

  ## What it is given

  A `MishkaCommerce.Delivery.Request`: the address, the weight with the box, the size of the box, where it is sent from, and
  the lines. It writes none of it down. It is asked only for a buyer who said a country, and only when every product of the
  cart has a weight, so `weight_grams` is never half of one. A request may gain fields, so match on those you read.

  ## What it answers

  `rates/1` is asked while a buyer waits, in a process of its own with a limit, together with the others, and again as the
  buyer presses the button. Each offer is read by `MishkaCommerce.Plugin.Carrier.Offer`, with names of atoms or of text, as decoded
  JSON has them. A courier that is slow, raises, refuses, answers in another currency or has one wrong offer is left out for
  this buyer with the reason, and the others stay. Nothing is shown in its place: a price nobody gave is no price.

  A courier that needs more of the address answers `{:needs, :postcode}` or `{:needs, :address}`.

  Lockers, a partner's counter and a bike courier are couriers too: `needs_label: false` for one that takes no label, and a
  `place` for one the buyer walks to. Both are kept with the order.

  ## Its keys and its state

  Its keys are its own, one set for each store. `state/1` is asked as the Shipping page is drawn and before each price, so it
  answers from what the plugin keeps, such as whether it has a key, and calls nobody.

  ## A parcel of it

  The other functions are for a parcel somebody packed, and each may be left out: a courier without one is one a person deals with by hand.

  | Function | Asked | Without it |
  |---|---|---|
  | `label/1` | as somebody buys the label | the number is typed by a person |
  | `paper/1` | to print the label again | it is printed at the courier |
  | `scans/1` | every few hours while the parcel is on the road | nobody follows it, unless the courier calls the plugin |
  | `page/1` | as a number is written | the buyer reads the number without a link |
  | `hear/2` | as somebody asks where it is, or reports a problem | a person calls the courier |

      @impl true
      def label(%{reference: id, service: service, request: request}) do
        {:ok, %{ref: "lb_1", number: "FP123", cost: Amount.of(request.currency, "7.10")}}
      end

      @impl true
      def scans(%{number: number}) do
        {:ok, [%{key: "9f2", kind: :picked_up, at: ~U[2026-07-31 14:20:00Z], place: "Portland, OR"}]}
      end

  **A label is bought once.** `label/1` is given the id of the parcel as `reference`. Asked again with one it knows, it answers the label it made. The same reference is
  given again when the answer never came, or came and could not be written.

  A courier that calls a webhook of the plugin does better than one that is asked: the plugin proves that the call is the courier's and hands the scans to
  `MishkaCommerce.Delivery.Tracking.heard/5`. Nothing of the address, the number or a scan belongs into a log.
  """

  use GuardedStruct, fragments: [MishkaCommerce.Plugin.Base]

  alias MishkaCommerce.Delivery.Request
  alias MishkaCommerce.{Events, Plugin}

  defmodule Offer do
    @moduledoc """
    One way a courier takes a parcel, and what it costs, as `c:MishkaCommerce.Plugin.Carrier.rates/1` answers it.

        Offer.builder(%{"service" => "air", "name" => "By air", "price" => %{"amount" => "19.00", "currency" => "USD"}})
    """

    use GuardedStruct

    alias MishkaPay.Money, as: PayMoney

    guardedstruct do
      field :service, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=60)",
        doc: "The courier's own word for it, one of a kind in the answer."

      field :name, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=80)",
        doc: "What the buyer reads."

      field :takes, String.t(),
        default: "",
        derives: "sanitize(trim) validate(string, max_len=80)",
        doc: "How long it takes, in words."

      field :price, Money.t(),
        enforce: true,
        validator: {__MODULE__, :priced},
        doc:
          "What the buyer pays, in the currency of the store. An amount, or the map JSON gives."

      field :ref, String.t(),
        derives: "validate(optional=[string, max_len=200])",
        doc: "What the courier calls this price, to buy the label at it."

      field :valid_until, DateTime.t(),
        validator: {__MODULE__, :moment},
        doc: "Till when it holds the price, a `DateTime` or ISO 8601 text."

      field :needs_label, boolean(),
        default: true,
        derives: "validate(boolean)",
        doc: "Whether the store sticks a label of the courier on the parcel."

      sub_field :place, struct() do
        field :name, String.t(),
          enforce: true,
          derives: "validate(string, not_empty, max_len=200)"

        field :address, String.t(), derives: "validate(optional=[string, max_len=400])"
        field :hours, String.t(), derives: "validate(optional=[string, max_len=400])"
      end

      dynamic_field :custom
    end

    @fields ~w(service name takes price ref valid_until needs_label place custom)a

    @doc false
    def priced(field, nil), do: {:error, field, "is no amount"}
    def priced(field, price), do: PayMoney.field(field, price)

    @doc false
    def moment(field, nil), do: {:ok, field, nil}
    def moment(field, %DateTime{} = moment), do: {:ok, field, moment}

    def moment(field, text) when is_binary(text) do
      case DateTime.from_iso8601(text) do
        {:ok, moment, _offset} -> {:ok, field, moment}
        {:error, _why} -> moment(field, :no_moment)
      end
    end

    def moment(field, _no_moment), do: {:error, field, "is no moment"}

    @doc "The name of the first field that is wrong in an answer, one of the contract's, or nil when none is named."
    @spec wrong(term()) :: String.t() | nil
    def wrong(errors) do
      names = errors |> List.wrap() |> Enum.flat_map(&named/1)
      Enum.find_value(@fields, &(&1 in names && to_string(&1)))
    end

    defp named(%{fields: fields}) when is_list(fields), do: fields
    defp named(%{field: field}), do: [field]
    defp named(_unnamed), do: []
  end

  defmodule Label do
    @moduledoc """
    A label a courier made, as `c:MishkaCommerce.Plugin.Carrier.label/1` answers it.

        Label.builder(%{"ref" => "lb_1", "number" => "FP123", "cost" => %{"amount" => "7.10", "currency" => "USD"}})
    """

    use GuardedStruct

    alias MishkaCommerce.Plugin.Carrier.{Link, Offer}

    defmodule Wanted do
      @moduledoc "The label a store wants, as a courier is given it. The address is in `request`, for this one call."

      use GuardedStruct

      guardedstruct do
        field :reference, String.t(),
          enforce: true,
          doc: "The parcel's id, the same each time its label is asked for."

        field :service, String.t(),
          enforce: true,
          doc: "The `service` of an offer of the courier."

        field :ref, String.t(), doc: "What the courier called the price it gave."
        field :name, String.t(), enforce: true, doc: "Who gets it."
        field :signature, boolean(), default: false, doc: "Whether they sign for it."

        field :request, struct(),
          enforce: true,
          doc: "A `MishkaCommerce.Delivery.Request` with the one parcel in `parcels`."
      end
    end

    guardedstruct do
      field :ref, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=200)",
        doc: "What the courier calls the label."

      field :number, String.t(),
        enforce: true,
        derives: "sanitize(trim) validate(string, not_empty, max_len=80)",
        doc: "What the buyer follows it with."

      field :name, String.t(),
        derives: "sanitize(trim) validate(optional=[string, max_len=80])",
        doc: "What people call the service."

      field :cost, Money.t(),
        enforce: true,
        validator: {Offer, :priced},
        doc: "What the store pays. An amount, or the map JSON gives."

      field :url, String.t(), validator: {Link, :https}, doc: "The courier's page of this parcel."
      field :expected_at, DateTime.t(), validator: {Offer, :moment}
    end
  end

  defmodule Link do
    @moduledoc "The address of a page of a courier, which a buyer opens: `https` alone."

    @doc "A guarded_struct validator: nothing, or an `https` address."
    @spec https(atom(), term()) :: {:ok, atom(), String.t() | nil} | {:error, atom(), String.t()}
    def https(field, nil), do: {:ok, field, nil}

    def https(field, "https://" <> _rest = url) when byte_size(url) <= 500 do
      if url =~ ~r/\s/, do: {:error, field, "is no address"}, else: {:ok, field, url}
    end

    def https(field, _another), do: {:error, field, "is no https address"}
  end

  defmodule Parcel do
    @moduledoc "A parcel a courier has, as it is asked about it: its own names for it, and no address."

    use GuardedStruct

    guardedstruct do
      field :site_id, String.t(), enforce: true
      field :reference, String.t(), enforce: true, doc: "The parcel's id, as `label/1` had it."
      field :number, String.t(), enforce: true

      field :ref, String.t(),
        doc: "What the courier calls the label, none for a number a person typed."
    end

    @doc "What a courier is told of a stored parcel."
    @spec of(struct()) :: t()
    def of(%{id: id, site_id: site_id, tracking_number: number, label_ref: ref}),
      do: struct!(__MODULE__, site_id: site_id, reference: id, number: number, ref: ref)
  end

  defmodule Scan do
    @moduledoc """
    One thing a courier says of a parcel, as `c:MishkaCommerce.Plugin.Carrier.scans/1` answers it.

        Scan.builder(%{"key" => "9f2", "kind" => "out", "at" => "2026-07-31T14:20:00Z", "place" => "Portland, OR"})

    | `kind` | The parcel |
    |---|---|
    | `:picked_up` | the courier has it |
    | `:moving` | is somewhere on its way |
    | `:out` | is on the van that brings it |
    | `:missed` | was at the door, and nobody was there |
    | `:delivered` | is with the buyer |
    | `:back` | goes or went back to the store |
    | `:lost` | is lost, by the word of the courier |
    | `:note` | anything else: it is shown and moves nothing |

    `key` is what makes it one scan, the courier's own id of it. Without one it is made of what the scan says.
    """

    use GuardedStruct

    alias MishkaCommerce.Plugin.Carrier.Offer

    guardedstruct do
      field :key, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=200])"

      field :kind, atom(),
        enforce: true,
        derives:
          "validate(enum=Atom[picked_up::moving::out::missed::delivered::back::lost::note])"

      field :at, DateTime.t(), enforce: true, validator: {__MODULE__, :moment}
      field :place, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=200])"
      field :words, String.t(), derives: "sanitize(trim) validate(optional=[string, max_len=300])"
    end

    @kinds Map.new(
             ~w(picked_up moving out missed delivered back lost note)a,
             &{to_string(&1), &1}
           )

    @doc false
    def moment(field, nil), do: {:error, field, "is no moment"}
    def moment(field, at), do: Offer.moment(field, at)

    @doc "Reads one scan, with names of atoms or of text, and gives it a key when it has none."
    @spec read(term()) :: {:ok, t()} | {:error, term()}
    def read(%{} = answered) when not is_struct(answered) do
      with {:ok, scan} <- answered |> known() |> builder(),
           do: {:ok, %{scan | at: precise(scan.at), key: scan.key || key(scan)}}
    end

    def read(_no_scan), do: {:error, :no_scan}

    defp known(%{"kind" => kind} = answered) when is_binary(kind),
      do: %{answered | "kind" => @kinds[kind] || kind}

    defp known(%{kind: kind} = answered) when is_binary(kind),
      do: %{answered | kind: @kinds[kind] || kind}

    defp known(answered), do: answered

    defp precise(at), do: DateTime.add(at, 0, :microsecond)

    defp key(%{kind: kind, at: at, place: place, words: words}) do
      said = Enum.join([kind, DateTime.to_unix(at, :microsecond), place, words], "|")
      :sha256 |> :crypto.hash(said) |> Base.encode16(case: :lower)
    end
  end

  @typedoc "What a store says to a courier of a parcel: that nobody knows where it is, or what went wrong."
  @type message :: :where_is_it | {:problem, String.t()}

  guardedstruct using: {__MODULE__, :joins} do
    callback :state, [site_id :: String.t()], :on | {:off, String.t()},
      doc:
        "Whether it can answer for the store now, or a sentence that says why not. It asks nobody."

    callback :rates,
             [request :: Request.t()],
             {:ok, [map()]} | {:needs, :postcode | :address} | {:error, String.t()},
             doc:
               "What it offers for the cart, each a `MishkaCommerce.Plugin.Carrier.Offer`, none for a place it does not reach."

    callback :label, [wanted :: struct()], {:ok, map()} | {:error, String.t()},
      optional: true,
      doc:
        "Makes the label a `MishkaCommerce.Plugin.Carrier.Label.Wanted` asks for, once for each `reference`, and answers a `MishkaCommerce.Plugin.Carrier.Label`."

    callback :paper,
             [parcel :: struct()],
             {:ok, %{type: String.t(), body: binary()}} | {:error, String.t()},
             optional: true,
             doc: "The paper of a label it made, `application/pdf` or `image/png`."

    callback :scans, [parcel :: struct()], {:ok, [map()]} | {:error, String.t()},
      optional: true,
      doc:
        "All it knows of a parcel, each a `MishkaCommerce.Plugin.Carrier.Scan`. What was said before may come again."

    callback :page, [number :: String.t()], String.t() | nil,
      optional: true,
      doc: "The `https` page a buyer follows the number on. It asks nobody."

    callback :hear, [parcel :: struct(), message :: message()], :ok | {:error, String.t()},
      optional: true,
      doc: "Takes a word of the store about a parcel."
  end

  @doc "The event the plugins of this kind join."
  @spec event() :: String.t()
  def event, do: Events.shipping_carriers()

  @doc false
  @spec joins(keyword()) :: Macro.t()
  def joins(opts), do: Plugin.joins(event(), opts)
end
