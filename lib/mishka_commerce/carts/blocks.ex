# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Carts.Blocks do
  @moduledoc """
  What the blocks of the cart and the checkout do beside drawing. Each is a stateful block of the CMS, a component of its own in the page, whose
  helpers call here and nothing else:

      mount           Blocks.mount(socket)
      update          Blocks.update(socket, site_id())
      handle_event    Blocks.pressed("commerce-cart", event, params, socket, site_id())
      handle_async    Blocks.finished(name, result, socket, site_id())

  ## One answer for all of them

  A press is answered with the whole cart (`MishkaCommerce.Carts.Shown`), and `refresh/2` hands the same one to every block of the cart on the page,
  so the lines, the sum and the icon change together and never show two sums. A block is found by its name, which is why the page draws each
  with its name as its `id`, once. The icon may stand in the layout as well, as `commerce-cart-icon-layout`.

  A block that a seller took off the page, or put a plugin's in place of, is simply not told. One of a plugin takes part by the attribute `shown`: it is
  handed the cart like the others when its name is one of `names/0`, or it asks `MishkaCommerce.Carts.shown/2` itself.

  ## Where the first cart comes from

  The page of the cart and of the checkout read it once (`MishkaCommerce.Storefront.Source`). A block takes that one, and again when the page read
  another, but never the same one twice: a page that is drawn again after a press still holds the one from before it.
  """

  require Phoenix.LiveView

  import Phoenix.Component, only: [assign: 2, assign: 3]

  alias MishkaCmsCore.Runtime.Compilers.Helpers
  alias MishkaCmsCore.Runtime.{Languages, LiveViewHelpers}
  alias MishkaCmsCore.Runtime.States.SiteState
  alias MishkaCommerce.{Carts, Mail, Storefront}
  alias MishkaCommerce.Carts.{Paying, Shown, Thanks, Who, Words}
  alias MishkaCommerce.Storefront.{Address, Source}
  alias Phoenix.LiveView

  @names ~w(commerce-cart commerce-cart-code commerce-cart-summary commerce-checkout-contact commerce-checkout-address) ++
           ~w(commerce-checkout-delivery commerce-checkout-pay)
  @pay "commerce-checkout-pay"
  @icon "commerce-cart-icon"
  @icons [@icon, "commerce-cart-icon-layout"]
  @looks 5
  @between 2_000
  @presses %{
    "add" => :add,
    "set" => :set,
    "code" => :code,
    "write" => :write,
    "deliver" => :deliver
  }

  @doc "The blocks that are handed the cart after a press, beside its icon."
  @spec names() :: [String.t()]
  def names, do: @names

  @doc "The module of a block as this site draws it, nil when no page drew it yet: then it is on none that is open."
  @spec resolved(String.t(), String.t()) :: module() | nil
  def resolved(name, site_id) do
    with {:ok, %{name: site}} <- SiteState.get(site_id),
         true <- name |> Helpers.module_name(site, "Component") |> Helpers.loaded?(),
         {:ok, module} <- LiveViewHelpers.resolve_component(name, site) do
      module
    else
      _none -> nil
    end
  end

  @doc "A block before it is given anything."
  @spec mount(LiveView.Socket.t()) :: {:ok, LiveView.Socket.t()}
  def mount(socket),
    do:
      {:ok, assign(socket, taken: nil, busy: false, way: nil, tried: "", had: nil, way_told: nil)}

  @doc "The block with the cart it draws: the one a press handed it, the one of the page, or its own read."
  @spec update(LiveView.Socket.t(), String.t()) :: {:ok, LiveView.Socket.t()}
  def update(%{assigns: assigns} = socket, site_id) do
    of_page = Source.cart(assigns[:page_source], site_id, assigns)

    cond do
      of_page != nil and of_page != assigns.taken ->
        {:ok, assign(socket, shown: of_page, taken: of_page)}

      match?(%Shown{}, assigns[:shown]) ->
        {:ok, socket}

      true ->
        {:ok, assign(socket, :shown, read(site_id, assigns))}
    end
  end

  @doc """
  The block of paying: the same, with the way to pay that is chosen. When the one the buyer had does not go with the delivery they picked since, it
  takes the one that belongs to it, cash to the courier or at the counter, else the first there is, and says so.
  """
  @spec paying(LiveView.Socket.t(), String.t()) :: {:ok, LiveView.Socket.t()}
  def paying(socket, site_id) do
    {:ok, %{assigns: %{shown: shown, way: way, had: had} = assigns} = socket} =
      update(socket, site_id)

    ways = if shown, do: shown.pay_ways, else: []
    key = way || (had && had.key)
    chosen = chosen(ways, Enum.find(ways, &(&1.key == key)), had)
    {:ok, assign(socket, Map.merge(Map.take(assigns, [:way_told]), chosen))}
  end

  defp chosen([], _kept, _had), do: %{}
  defp chosen([first | _ways], nil, nil), do: %{way: first.key, had: first}
  defp chosen(ways, nil, had), do: instead(ways, had)
  defp chosen(_ways, %{key: key} = kept, %{key: key}), do: %{way: key, had: kept}
  defp chosen(_ways, kept, _another), do: %{way: kept.key, had: kept, way_told: nil}

  defp instead(ways, had) do
    way = (had.at_the_door && Enum.find(ways, & &1.at_the_door)) || hd(ways)
    said = Words.said(:way_changed, before: had.label, now: way.label)
    %{way: way.key, had: way, way_told: said}
  end

  defp read(site_id, assigns) do
    case Who.of(site_id, assigns) do
      nil -> site_id |> Storefront.visitor(assigns) |> Shown.none()
      who -> Carts.shown(who, depth: depth(assigns))
    end
  end

  @doc """
  The button that puts a product in, with why nothing can be bought now. It has no cart until it is pressed, and asks no row: that the store is
  paused is said by the product it is given.
  """
  @spec offered(LiveView.Socket.t(), String.t()) :: {:ok, LiveView.Socket.t()}
  def offered(socket, site_id),
    do:
      {:ok,
       assign(socket, :paused, if(Carts.missing(site_id) != [], do: Words.said(:no_checkout)))}

  @doc "The icon with how many units there are: from the page, from a press, or one read of its own."
  @spec counted(LiveView.Socket.t(), String.t()) :: {:ok, LiveView.Socket.t()}
  def counted(%{assigns: assigns} = socket, site_id) do
    of_page = Source.cart(assigns[:page_source], site_id, assigns)

    cond do
      of_page != nil and of_page != assigns.taken ->
        {:ok, assign(socket, units: of_page.units, taken: of_page)}

      assigns[:units] != nil ->
        {:ok, socket}

      true ->
        {:ok, assign(socket, :units, site_id |> Who.of(assigns) |> Carts.units())}
    end
  end

  @doc "How often the thanks ask for a payment that is not told yet."
  @spec looks() :: pos_integer()
  def looks, do: @looks

  @doc """
  The thanks, of the page or read again. While the payment is not told yet it asks the provider a few times, each a while after the one before, and
  loads the page again once there is an order.
  """
  @spec thanked(LiveView.Socket.t(), String.t()) :: {:ok, LiveView.Socket.t()}
  def thanked(%{assigns: %{look: look} = assigns} = socket, site_id) do
    shown = thanks(assigns, site_id)
    asks? = (shown && shown.state == :waiting) and LiveView.connected?(socket)
    socket = assign(socket, :shown, shown)

    cond do
      not asks? or look >= @looks -> {:ok, socket}
      look == 0 and not assigns.busy -> {:ok, begins(socket)}
      true -> {:ok, looks_again(socket, site_id)}
    end
  end

  defp begins(socket), do: socket |> assign(:busy, true) |> later(1)

  defp thanks(%{page_source: %Source{thanks: %Thanks{} = thanks}}, _site_id), do: thanks

  defp thanks(assigns, site_id) do
    with %{} = visitor <- Storefront.visitor(site_id, assigns),
         do: site_id |> Who.of(assigns) |> Thanks.of(visitor)
  end

  defp later(%{assigns: %{myself: myself}} = socket, look) do
    LiveView.send_update_after(myself, [look: look], look * @between)
    socket
  end

  defp looks_again(%{assigns: assigns} = socket, site_id) do
    who = Who.of(site_id, assigns)
    if who, do: LiveView.start_async(socket, :look, fn -> Paying.look(who) end), else: socket
  end

  defp depth(%{shown: %Shown{depth: depth}}), do: depth
  defp depth(%{page_source: %Source{cart: %Shown{depth: depth}}}), do: depth
  defp depth(_any_page), do: :cart

  @doc """
  Runs a press of a block and hands the answer to all of them. The one to pay asks a provider, so it runs beside the page, in a process that is told
  the language of the page and whose words it speaks.
  """
  @spec pressed(String.t(), String.t(), map(), LiveView.Socket.t(), String.t()) ::
          {:noreply, LiveView.Socket.t()}
  def pressed(_block, "pay", _typed, %{assigns: %{busy: true}} = socket, _site_id),
    do: {:noreply, socket}

  def pressed(block, "pay", typed, %{assigns: assigns} = socket, site_id) do
    case Who.of(site_id, assigns) do
      nil -> {:noreply, nobody(socket, block)}
      who -> {:noreply, pays(socket, who, typed)}
    end
  end

  def pressed(block, press, typed, %{assigns: assigns} = socket, site_id)
      when is_map_key(@presses, press) do
    case Who.of(site_id, assigns) do
      nil ->
        {:noreply, nobody(socket, block)}

      who ->
        opts = [depth: depth(assigns), all: all?(assigns)]
        shown = apply(Carts, @presses[press], [who, typed, opts])
        tried = Words.typed(typed["code"], 100)
        kept = assign(socket, way: typed["way"] || assigns[:way], tried: tried)
        {:noreply, refresh(kept, %{shown | by: block}, site_id)}
    end
  end

  def pressed(_block, _unknown, _typed, socket, _site_id), do: {:noreply, socket}

  defp pays(socket, %{site_id: site_id} = who, typed) do
    language = Languages.spoken()

    socket
    |> assign(busy: true, way: typed["way"])
    |> LiveView.start_async(:pay, fn ->
      Mail.Words.speaking(language, site_id, fn -> Paying.pay(who, typed) end)
    end)
  end

  defp nobody(%{assigns: %{shown: shown}} = socket, block) do
    said = %{said: Words.said(:no_cart), tone: :bad, by: block, nth: "1"}
    assign(socket, :shown, Map.merge(shown || struct!(Shown, []), said))
  end

  defp all?(%{shown: %Shown{all: all}}), do: all
  defp all?(_no_form), do: false

  @doc "What a press that took its time came to: the page of the provider, the next page, or what there is to look at."
  @spec finished(atom(), term(), LiveView.Socket.t(), String.t()) ::
          {:noreply, LiveView.Socket.t()}
  def finished(:pay, {:ok, {:leave, url}}, socket, _site_id),
    do: {:noreply, LiveView.redirect(socket, external: url)}

  def finished(:pay, {:ok, {:go, address}}, socket, _site_id),
    do: {:noreply, LiveView.redirect(socket, to: address)}

  def finished(:pay, {:ok, {:stay, shown}}, socket, site_id),
    do: {:noreply, ready_again(socket, %{shown | by: @pay}, site_id)}

  def finished(:pay, {:exit, _reason}, %{assigns: assigns} = socket, site_id) do
    said = %{said: Words.said(:again), tone: :bad, by: @pay, nth: "again"}
    shown = site_id |> read(assigns) |> Map.merge(said)
    {:noreply, ready_again(socket, shown, site_id)}
  end

  def finished(:look, {:ok, true}, %{assigns: assigns} = socket, site_id) do
    visitor = Storefront.visitor(site_id, assigns)

    case site_id |> Who.of(assigns) |> Thanks.of(visitor) do
      %{state: :waiting} ->
        {:noreply, later(socket, assigns.look + 1)}

      _told ->
        {:noreply, LiveView.redirect(socket, to: Address.page(visitor, "commerce:thanks") || "/")}
    end
  end

  def finished(:look, _not_yet, %{assigns: %{look: look}} = socket, _site_id),
    do: {:noreply, later(socket, look + 1)}

  defp ready_again(socket, shown, site_id),
    do: socket |> assign(:busy, false) |> refresh(shown, site_id)

  @doc "Gives `shown` to the pressed block and to every other one of the cart on the page."
  @spec refresh(LiveView.Socket.t(), Shown.t(), String.t()) :: LiveView.Socket.t()
  def refresh(socket, %Shown{} = shown, site_id) do
    for name <- @names, module = resolved(name, site_id), module != nil do
      LiveView.send_update(module, id: name, shown: shown)
    end

    if module = resolved(@icon, site_id) do
      for id <- @icons, do: LiveView.send_update(module, id: id, units: shown.units)
    end

    assign(socket, :shown, shown)
  end
end
