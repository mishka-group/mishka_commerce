# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Extend.DeliveryCells do
  @moduledoc "The cells of \"Deliveries\" on Developers (`MishkaCommerce.Extend.WebhookDelivery`)."

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Extend.Outward
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Extend.HookWords
  alias MishkaCommerceWeb.Shared.Pages

  @pages %{"order" => "/commerce/orders/:id", "product" => "/commerce/products/:id"}

  @doc "Which event it was."
  @spec event(map()) :: Phoenix.LiveView.Rendered.t()
  def event(%{event: event}), do: code(event, "text-[#17161a]")

  @doc "What it was about: a link to the record, or that it was a test."
  @spec about(map()) :: Phoenix.LiveView.Rendered.t()
  def about(%{test: true}) do
    assigns = %{__changed__: nil}

    ~H"""
    <Components.chip>{gettext("Test")}</Components.chip>
    """
  end

  def about(%{event: event, record_id: id, called: called}) do
    sort = Outward.carries(event)
    page = @pages[sort] && Pages.path(@pages[sort], id: id)
    assigns = %{__changed__: nil, page: page, words: called || record(sort)}

    ~H"""
    <.link
      :if={@page}
      navigate={@page}
      class="relative z-[1] text-[11.5px] font-semibold whitespace-nowrap text-[#4f4bcc] no-underline"
    ><bdi>{@words}</bdi></.link>
    <bdi :if={!@page} class="text-[11.5px] font-semibold text-[#3a382f]">{@words}</bdi>
    """
  end

  defp record("order"), do: gettext("The order")
  defp record("product"), do: gettext("The product")
  defp record("variant"), do: gettext("The variant")
  defp record(_another), do: gettext("The record")

  @doc "The address it went to, and that the webhook is gone when it is."
  @spec to(map()) :: Phoenix.LiveView.Rendered.t()
  def to(%{webhook: %{secret_url: url, removed_at: removed}}) do
    words = String.replace_prefix(url, "https://", "")
    code(if(removed, do: gettext("{$address} (removed)", address: words), else: words), nil)
  end

  defp code(words, class) do
    assigns = %{__changed__: nil, words: words, class: class}

    ~H"""
    <bdi
      dir="ltr"
      title={@words}
      class={["block truncate text-[11px]", @class || "text-[#6f6d68]", Components.mono_font()]}
    >{@words}</bdi>
    """
  end

  @doc "What the address answered, and what comes next."
  @spec answer(map()) :: Phoenix.LiveView.Rendered.t()
  def answer(delivery) do
    assigns = %{__changed__: nil, entry: pill(delivery)}

    ~H"""
    <Components.pill entry={@entry} />
    """
  end

  defp pill(%{state: :sent, status_code: code}), do: Design.pill(:ok, to_string(code))
  defp pill(%{state: :waiting, tries: 0}), do: Design.pill(:info, gettext("On its way"))

  defp pill(%{state: :waiting, next_try_at: at} = delivery) do
    if at && DateTime.after?(at, DateTime.utc_now()),
      do:
        Design.pill(
          :warn,
          gettext("{$why}, again {$when}", why: why(delivery), when: Localized.ago(at))
        ),
      else: Design.pill(:warn, gettext("{$why}, again in a minute", why: why(delivery)))
  end

  defp pill(%{state: :lost, failure: :off}),
    do: Design.pill(:mute, gettext("Not sent, it was off"))

  defp pill(%{state: :lost, tries: tries} = delivery) do
    Design.pill(
      :bad,
      gettext(
        ".input {$count :number}\n.input {$why :string}\n.match $count\none {{{$why}, tried once}}\n* {{{$why}, tried {$count} times}}",
        count: tries,
        why: why(delivery)
      )
    )
  end

  @doc "Why the last try did not arrive, in a word or two."
  @spec why(map()) :: String.t()
  def why(%{failure: failure, status_code: code}) when failure in [:answer, :redirect],
    do: to_string(code)

  def why(%{failure: :no_answer}), do: gettext("No answer")
  def why(%{failure: :no_way}), do: gettext("Not reached")
  def why(%{failure: :address}), do: gettext("Address refused")
  def why(%{failure: :unreadable}), do: gettext("Its secret is lost")
  def why(_broken), do: gettext("Could not be sent")

  @doc "How long the last try took."
  @spec took(map()) :: String.t()
  def took(%{took_ms: nil}), do: ""
  def took(%{took_ms: ms}), do: HookWords.time(ms)

  @doc "When it happened."
  @spec at(map()) :: String.t()
  def at(%{inserted_at: at}), do: Localized.ago(at)

  @doc "Whether it can be sent again: it was given up, and its webhook is there and on."
  @spec again?(map()) :: boolean()
  def again?(%{state: :lost, webhook: %{on: true}}), do: true
  def again?(_another), do: false

  @doc "The calls that were given up, or all."
  @spec only(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def only(query, "lost", _state), do: Ash.Query.filter(query, state == :lost)
  def only(query, _all, _state), do: query

  @doc "The words of a list of failed ones that has none."
  @spec nothing(map()) :: %{title: String.t(), text: String.t(), clear: String.t()}
  def nothing(_state) do
    %{
      title: gettext("None of them failed"),
      text: gettext("Every call of these 30 days got its answer, or is still being tried."),
      clear: gettext("Show all deliveries")
    }
  end

  @doc "The line under the words of an empty list."
  @spec empty() :: String.t()
  def empty, do: gettext("The next event a webhook listens to sends the first one.")

  @doc "The button that reads older calls."
  @spec more() :: String.t()
  def more, do: gettext("Show more")
end
