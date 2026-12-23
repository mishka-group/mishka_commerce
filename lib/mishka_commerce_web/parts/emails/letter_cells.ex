# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Parts.Emails.LetterCells do
  @moduledoc """
  The cells of "What was sent" (`MishkaCommerce.Mail.Letter`).

  The list takes out what its reader may not see (`MishkaCommerceWeb.Templates.Gate.open/1`), so an address that is not there is one
  that is hidden, but for a letter whose reason is that it had none.
  """

  use Phoenix.Component
  use Gettext, backend: MishkaCmsCore.Gettext

  require Ash.Query

  alias MishkaCmsCore.Localized
  alias MishkaCommerce.Mail.{Kind, Letter, Why}
  alias MishkaCommerceWeb.{Components, Design}
  alias MishkaCommerceWeb.Parts.Emails.Cells

  @doc "Which email it was, with its subject."
  @spec email(map()) :: Phoenix.LiveView.Rendered.t()
  def email(letter) do
    assigns = %{__changed__: nil, letter: letter, name: name(letter.email)}

    ~H"""
    <span class="block min-w-0">
      <span class="flex flex-wrap items-center gap-1.5 text-[12.5px] font-bold text-[#17161a]">
        {@name}
        <Components.chip :if={@letter.trial}>{gettext("Sent as a test")}</Components.chip>
        <Components.chip :if={@letter.test}>{gettext("Test order")}</Components.chip>
        <Components.chip :if={@letter.channel != "email"} icon="puzzle" plugin>
          {@letter.channel}
        </Components.chip>
      </span>
      <bdi
        :if={@letter.subject}
        lang={@letter.language}
        class="mt-0.5 block text-[11.5px] font-medium text-[#6f6d68] [overflow-wrap:anywhere]"
      >
        {@letter.subject}
      </bdi>
    </span>
    """
  end

  defp name(key) do
    case Enum.find(Kind.own(), &(&1.key == key)) do
      nil -> key
      kind -> Cells.words(kind.label)
    end
  end

  @doc "Who it went to, for who may see the buyers."
  @spec to(map()) :: Phoenix.LiveView.Rendered.t()
  def to(letter) do
    assigns = %{
      __changed__: nil,
      address: seen(letter.to) || nobody(letter),
      name: seen(letter.name)
    }

    ~H"""
    <span class="block min-w-0 text-[12px] [overflow-wrap:anywhere]">
      <bdi :if={@name} class="block font-semibold text-[#17161a]">{@name}</bdi>
      <bdi :if={is_binary(@address)} class="font-medium text-[#5c5a54]">{@address}</bdi>
      <span :if={@address == :nobody} class="font-medium text-[#6f6d68]">{gettext("Nobody")}</span>
      <span
        :if={@address == :hidden}
        title={gettext("You need the permission for orders or customers.")}
        class="font-medium text-[#6f6d68]"
      >
        {gettext("Hidden from you")}
      </span>
    </span>
    """
  end

  defp seen(value) when value in [nil, ""], do: nil
  defp seen(value), do: to_string(value)

  defp nobody(%{reason: reason}) when reason in [:no_address, :no_test_address], do: :nobody
  defp nobody(_letter), do: :hidden

  @doc "How it went, and why it did not."
  @spec state(map()) :: Phoenix.LiveView.Rendered.t()
  def state(letter) do
    assigns = %{
      __changed__: nil,
      pill: pill(letter),
      why: Why.text(letter.reason),
      detail: seen(letter.detail)
    }

    ~H"""
    <span class="block min-w-0">
      <Components.pill entry={@pill} />
      <span :if={@why} class="mt-1 block text-[11.5px] font-medium text-[#6f6d68]">{@why}</span>
      <bdi
        :if={@detail}
        class="mt-0.5 block text-[11px] font-medium text-[#6f6d68] [overflow-wrap:anywhere]"
      >
        {@detail}
      </bdi>
    </span>
    """
  end

  defp pill(%{state: :sent, opened_at: %DateTime{}}), do: Design.pill(:ok, gettext("Opened"))
  defp pill(%{state: state}), do: Design.pill(tone(state), word(state))

  defp tone(:sent), do: :ok
  defp tone(state) when state in [:waiting, :handed], do: :info
  defp tone(:skipped), do: :mute
  defp tone(_failed), do: :bad

  defp word(:waiting), do: gettext("Waiting")
  defp word(:handed), do: gettext("On its way")
  defp word(:sent), do: gettext("Sent")
  defp word(:failed), do: gettext("Not sent")
  defp word(:skipped), do: gettext("Held back")
  defp word(:bounced), do: gettext("Came back")

  @doc "When it was written."
  @spec at(DateTime.t()) :: Phoenix.LiveView.Rendered.t()
  def at(at) do
    assigns = %{__changed__: nil, at: at}

    ~H"""
    <time
      datetime={DateTime.to_iso8601(@at)}
      title={Localized.datetime(@at)}
      class="text-[11.5px] font-medium text-[#6f6d68]"
    >
      {Localized.ago(@at)}
    </time>
    """
  end

  @doc "The states a letter can be in, to pick from."
  @spec state_options() :: [{String.t(), String.t()}]
  def state_options, do: Enum.map(Letter.states(), &{word(&1), to_string(&1)})

  @doc "The emails of Commerce, to pick from."
  @spec email_options() :: [{String.t(), String.t()}]
  def email_options, do: Cells.choices(Kind.own())

  @doc "The list without what another way did not take: an email was the only message to that buyer."
  @spec taken(Ash.Query.t(), term(), map()) :: Ash.Query.t()
  def taken(query, _value, _state),
    do: Ash.Query.filter(query, is_nil(reason) or reason != :not_taken)

  @doc "Whether a letter can be sent once more."
  @spec again?(map(), map()) :: boolean()
  def again?(%{trial: trial?, state: state}, _state),
    do: not trial? and state in [:sent, :failed, :bounced]
end
