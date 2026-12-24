# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Sending do
  @moduledoc """
  What the job of a letter does before anything is sent: whether it may still go, and what is in it. It runs outside a transaction,
  as a plugin may be asked, and is done again from the start when the job is tried again.

  It is asked as late as it can be: a buyer who paid a minute ago gets no "we wait for your payment", and one who pressed the stop link
  gets no advert that was written before. A store without a way to pay on a page has the order behind the button of "Pay now", with
  how to pay in it.
  """

  alias MishkaCmsCore.Mail, as: Mailer
  alias MishkaCommerce.{Buyers, Events, Failure, PluginRun, Plugins, Settings, Stock}
  alias MishkaCommerce.Buyers.Customer
  alias MishkaCommerce.Carts.{CartReminder, LeftGoods, Reminding}
  alias MishkaCommerce.Catalogue.Variant

  alias MishkaCommerce.Mail.{
    AsItIs,
    BehindLink,
    Goods,
    Html,
    Kind,
    LinkPages,
    Links,
    Moments,
    ParcelMoments,
    Plain,
    Sample,
    Sender,
    Templates,
    Words,
    Writer
  }

  alias MishkaCommerce.Orders.{Facts, Unpaid}
  alias MishkaCommerce.Plugin.EmailChannel
  alias MishkaCommerce.Store.{Mailbox, Mailboxes}

  @test_address "commerce.emails.test_address"

  @to_pay ["wait", "payfail", "paylink"]

  @type ready :: %{to: String.t(), subject: String.t(), sheet: struct(), kind: Kind.t()}

  @doc "What is to be sent, why nothing is, or an error to try again."
  @spec ready(struct()) ::
          {:ok, ready()} | {:skip, atom()} | {:skip, atom(), String.t()} | {:error, term()}
  def ready(%{site_id: site_id} = letter) do
    with {:ok, kind} <- kind(letter),
         template = Templates.of(letter.email, site_id),
         :ok <- on(kind, template, letter),
         {:ok, order} <- order(letter),
         :ok <- still(letter, order),
         {:ok, to} <- to(letter),
         :ok <- agreed(kind, letter, to),
         {:ok, about} <- about(kind, letter, order, to) do
      written(kind, template, letter, about, to)
    end
  end

  defp kind(%{email: email, site_id: site_id}) do
    case Kind.fetch(email, site_id) do
      {:ok, kind} -> {:ok, kind}
      :error -> {:skip, :switched_off}
    end
  end

  defp on(_kind, _template, %{trial: true}), do: :ok
  defp on(_kind, _template, %{by_hand: true}), do: :ok

  defp on(kind, template, _letter),
    do: if(Templates.on?(kind, template), do: :ok, else: {:skip, :switched_off})

  defp order(%{order_id: nil}), do: {:ok, nil}

  defp order(%{order_id: id, site_id: site_id}) do
    case MishkaCommerce.get_order(id, tenant: site_id, authorize?: false, load: [:lines]) do
      {:ok, order} -> {:ok, order}
      {:error, _gone} -> {:skip, :no_longer}
    end
  end

  defp still(%{trial: true}, _order), do: :ok

  defp still(%{cart_id: "" <> id, site_id: site_id}, _order),
    do: if(Reminding.still?(id, site_id), do: :ok, else: {:skip, :no_longer})

  defp still(%{email: email, again_of: nil, shipment_id: nil}, order),
    do: if(Moments.still?(email, order), do: :ok, else: {:skip, :no_longer})

  defp still(%{email: email, again_of: nil, shipment_id: id, site_id: site_id}, _order) do
    parcel = ParcelMoments.parcel(id, site_id)

    if parcel != nil and ParcelMoments.still?(email, parcel),
      do: :ok,
      else: {:skip, :no_longer}
  end

  defp still(_again, _order), do: :ok

  defp to(%{test: true, channel: channel}) when channel != "email", do: {:skip, :not_taken}

  defp to(%{test: true, trial: false, site_id: site_id}) do
    case Settings.get(@test_address, site_id) do
      address when is_binary(address) and address != "" -> {:ok, address}
      _none -> {:skip, :no_test_address}
    end
  end

  defp to(%{to: to}) when to not in [nil, ""], do: {:ok, to_string(to)}
  defp to(%{channel: "email"}), do: {:skip, :no_address}
  defp to(%{phone: phone}) when phone not in [nil, ""], do: {:ok, nil}
  defp to(_letter), do: {:skip, :no_address}

  defp agreed(_kind, %{trial: true}, _to), do: :ok
  defp agreed(_kind, %{test: true}, _to), do: :ok

  defp agreed(kind, %{cart_id: "" <> id, site_id: site_id}, to) do
    if id |> Reminding.of(site_id) |> Reminding.agreed?(),
      do: quiet(kind, to, site_id),
      else: {:skip, :no_consent}
  end

  defp agreed(%{advert: true} = kind, %{site_id: site_id} = letter, to) do
    news = if letter.channel == "email", do: :email, else: :sms

    case customer(letter) do
      %Customer{} = customer ->
        if Buyers.agreed?(customer, news),
          do: quiet(kind, to, site_id),
          else: {:skip, :no_consent}

      nil ->
        {:skip, :no_consent}
    end
  end

  defp agreed(kind, %{site_id: site_id}, to), do: quiet(kind, to, site_id)

  defp quiet(kind, to, site_id) do
    cond do
      is_nil(to) or not Kind.stoppable?(kind) -> :ok
      Mailboxes.quiet?(to, site_id) -> {:skip, :stopped}
      LinkPages.stoppable?(site_id) -> :ok
      true -> {:skip, :no_stop_page}
    end
  end

  defp customer(%{customer_id: nil}), do: nil

  defp customer(%{customer_id: id, site_id: site_id}) do
    case Ash.get(Customer, id,
           tenant: site_id,
           authorize?: false,
           not_found_error?: false,
           load: [:merged_into]
         ) do
      {:ok, %{merged_into: %Customer{} = kept}} -> kept
      {:ok, customer} -> customer
      {:error, _none} -> nil
    end
  end

  defp about(kind, %{trial: true} = letter, _order, _to),
    do: {:ok, Sample.about(kind, letter.language, letter.site_id)}

  defp about(kind, %{site_id: site_id} = letter, order, to) do
    base = %{
      site_id: site_id,
      language: letter.language,
      name: letter.name,
      order: order,
      parcel: ParcelMoments.parcel(letter.shipment_id, site_id),
      customer_id: letter.customer_id,
      customer: kind.key == "credit" && customer(letter),
      words: letter.words,
      days: days(order, site_id),
      test: letter.test,
      stop: stop(kind, letter, to),
      button: button(kind, letter, order)
    }

    base = Map.merge(base, left(letter))

    with {:ok, link} <- link(kind, letter, order), do: {:ok, Map.put(base, :link, link)}
  end

  defp left(%{cart_id: "" <> id, site_id: site_id, language: language}),
    do: %{bought: id |> Reminding.of(site_id) |> LeftGoods.of(language)}

  defp left(_of_no_cart), do: %{}

  defp button(%{key: "retok"}, %{link: link}, _order) when link in [nil, ""], do: "See the order"

  defp button(%{key: key}, _letter, %{} = order) when key in @to_pay do
    if BehindLink.ways(order) == [], do: "See the order"
  end

  defp button(_kind, _letter, _order), do: nil

  defp days(%{unpaid_until: %DateTime{} = until}, _site_id),
    do: until |> DateTime.diff(DateTime.utc_now(), :hour) |> Kernel./(24) |> ceil() |> max(1)

  defp days(_order, site_id), do: Unpaid.days(site_id)

  defp stop(kind, %{site_id: site_id, language: language}, to) do
    if to && Kind.stoppable?(kind) do
      {:ok, key} = Ash.transact(Mailbox, fn -> Mailboxes.key(to, site_id) end)
      Links.stop(key, language, site_id)
    end
  end

  defp link(_kind, %{link: link}, _order) when link not in [nil, ""], do: {:ok, link}

  defp link(
         _kind,
         %{cart_id: "" <> _id, once: once, language: language, site_id: site_id},
         _order
       ) do
    %{key: key} = Ash.get!(CartReminder, once, tenant: site_id, authorize?: false)
    {:ok, Links.cart(key, language, site_id)}
  end

  defp link(%{key: key}, %{request_id: id, language: language, site_id: site_id}, _order)
       when key in ["backask", "backstock"] and id != nil do
    case Stock.letter(id, site_id) do
      {:ok, %{key: request}} when key == "backask" ->
        {:ok, Links.confirm(request, language, site_id)}

      {:ok, %{variant_id: variant_id}} ->
        {:ok, product(variant_id, language, site_id)}

      :silent ->
        {:skip, :stopped}
    end
  end

  defp link(%{key: kind}, %{key: key, language: language, site_id: site_id}, %{})
       when kind in @to_pay,
       do: {:ok, Links.pay(key, language, site_id)}

  defp link(%{advert: false}, %{key: key, language: language, site_id: site_id}, %{}),
    do: {:ok, Links.order(key, language, site_id)}

  defp link(_kind, %{language: language, site_id: site_id}, _order),
    do: {:ok, Links.shop(language, site_id)}

  defp product(variant_id, language, site_id) do
    with {:ok, %{product_id: id}} <-
           Ash.get(Variant, variant_id, tenant: site_id, authorize?: false),
         %{href: "" <> path} <- Goods.product(id, language, site_id) do
      Links.whole(path, site_id)
    else
      _no_page -> Links.shop(language, site_id)
    end
  end

  defp written(kind, template, %{site_id: site_id} = letter, about, to) do
    kind = AsItIs.kind(kind, about[:order])
    words = Templates.words(kind, template, letter.language, site_id)

    with {:ok, sheet} <- Writer.sheet(kind, words, code(letter, template), about),
         {:ok, sheet} <- asked(sheet, letter, about[:order]) do
      sheet = marked(sheet, letter)
      {:ok, %{to: to, subject: sheet.subject, sheet: sheet, kind: kind}}
    end
  end

  defp code(%{cart_id: "" <> _id, words: words}, _template), do: words["code"]
  defp code(_letter, template), do: template && template.code

  defp asked(sheet, %{trial: true}, _order), do: {:ok, sheet}

  defp asked(sheet, %{site_id: site_id} = letter, order) do
    payload = %{
      email: letter.email,
      language: sheet.language,
      order: order && Facts.of(order),
      subject: sheet.subject,
      body: sheet.text
    }

    case PluginRun.ask(Events.email_before_send(), payload, site_id) do
      {:ok, %{subject: subject, body: body}} when is_binary(subject) and is_binary(body) ->
        {:ok, %{sheet | subject: subject, text: body}}

      {:ok, _wrong} ->
        {:skip, :plugin}

      {:refuse, sentence} ->
        {:skip, :plugin, sentence}
    end
  end

  defp marked(sheet, %{test: test, trial: trial, site_id: site_id}) when test or trial do
    mark = Words.speaking(sheet.language, site_id, fn -> Words.said(:test) end)
    %{sheet | subject: "[#{mark}] #{sheet.subject}"}
  end

  defp marked(sheet, _real), do: sheet

  ## The email itself

  @doc "The email as the core's mailer takes it, with the headers a mail program offers its own stop button by."
  @spec email(ready(), struct()) :: Swoosh.Email.t()
  def email(%{to: to, subject: subject, sheet: sheet}, %{site_id: site_id} = letter) do
    sender = Sender.of(site_id)

    site_id
    |> Mailer.email(
      to: to,
      subject: subject,
      html: Html.render(sheet),
      text: Plain.render(sheet)
    )
    |> Swoosh.Email.from({sender.name, sender.address})
    |> Swoosh.Email.header("X-Entity-Ref-ID", letter.id)
    |> stop_button(sheet.stop)
  end

  defp stop_button(email, nil), do: email

  defp stop_button(email, %{at_once: href}) do
    email
    |> Swoosh.Email.header("List-Unsubscribe", "<#{href}>")
    |> Swoosh.Email.header("List-Unsubscribe-Post", "List-Unsubscribe=One-Click")
  end

  ## By a way of a plugin

  @doc "Sends a letter by the plugin of its channel: `{:sent, id}`, why not, or an error to try again."
  @spec by_plugin(ready(), struct()) ::
          {:sent, String.t() | nil}
          | {:skip, atom()}
          | {:refused, String.t()}
          | {:error, term()}
  def by_plugin(ready, %{site_id: site_id, channel: channel} = letter) do
    with {:ok, plugin} <- Plugins.fetch(EmailChannel, channel, site_id),
         message = message(ready, letter),
         {:ok, true} <- Failure.guarded(plugin, :takes?, [message, site_id]) do
      case Failure.guarded(plugin, :send, [message, site_id]) do
        {:ok, {:ok, id}} when is_binary(id) or is_nil(id) -> {:sent, id}
        {:ok, {:refused, sentence}} when is_binary(sentence) -> {:refused, sentence}
        _failed -> {:error, :channel}
      end
    else
      {:ok, false} -> {:skip, :not_taken}
      :error -> {:skip, :not_taken}
      _wrong -> {:error, :channel}
    end
  end

  defp message(%{to: to, subject: subject, sheet: sheet}, letter) do
    order =
      letter.order_id &&
        MishkaCommerce.get_order!(letter.order_id, tenant: letter.site_id, authorize?: false)

    struct!(EmailChannel.Message,
      id: letter.id,
      email: letter.email,
      language: sheet.language,
      to: to,
      phone: letter.phone,
      name: letter.name,
      subject: subject,
      plain: Plain.render(sheet),
      text: sheet.text,
      link: sheet.button && sheet.button.href,
      order: order && Facts.of(order)
    )
  end
end
