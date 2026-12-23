# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Domains do
  @moduledoc """
  What the domain of a store's emails says of them, read from its public records:

    * **SPF**, which servers may send for it;
    * **DKIM**, the key each email is signed with. Its record stands under a name only the provider knows, so it is found for the
      names providers use most and otherwise `:unknown`, never "missing";
    * **DMARC**, what a mailbox does with an email that is neither.

  It asks the name servers, so call it from a task of a page and not from its render. `lookup:` of
  `config :mishka_commerce, MishkaCommerce.Mail.Domains` puts another function in their place, `fn name -> [text] | :error end`.
  """

  @selectors ~w(default selector1 selector2 google k1 k2 s1 s2 mail dkim resend pm mandrill)
  @wait 3_000

  @type state :: :passes | :missing | :unknown
  @type dns :: %{
          kind: :spf | :dkim | :dmarc,
          name: String.t(),
          value: String.t() | nil,
          state: state()
        }

  @doc "The records of the domain of `address`, or `[]` for one that is not public, such as `localhost.test`."
  @spec check(String.t()) :: [dns()]
  def check(address) do
    domain = address |> String.split("@") |> List.last() |> String.downcase()
    if public?(domain), do: [spf(domain), dkim(domain), dmarc(domain)], else: []
  end

  @doc "The domain of an address."
  @spec of(String.t()) :: String.t()
  def of(address), do: address |> String.split("@") |> List.last()

  defp public?(domain) do
    String.contains?(domain, ".") and
      not Enum.any?(~w(.test .localhost .local .invalid .example), &String.ends_with?(domain, &1))
  end

  defp spf(domain), do: record(:spf, domain, texts(domain), "v=spf1")

  defp dmarc(domain),
    do: record(:dmarc, "_dmarc." <> domain, texts("_dmarc." <> domain), "v=dmarc1")

  defp record(kind, name, :error, _starts),
    do: %{kind: kind, name: name, value: nil, state: :unknown}

  defp record(kind, name, texts, starts) do
    value = Enum.find(texts, &(&1 |> String.downcase() |> String.starts_with?(starts)))
    %{kind: kind, name: name, value: value, state: if(value, do: :passes, else: :missing)}
  end

  defp dkim(domain) do
    @selectors
    |> Task.async_stream(&key(&1, domain),
      max_concurrency: length(@selectors),
      timeout: @wait * 2,
      on_timeout: :kill_task
    )
    |> Enum.find_value(
      %{kind: :dkim, name: "_domainkey." <> domain, value: nil, state: :unknown},
      fn
        {:ok, %{} = found} -> found
        _none -> nil
      end
    )
  end

  defp key(selector, domain) do
    name = selector <> "._domainkey." <> domain

    with [_ | _] = texts <- texts(name),
         value when is_binary(value) <- Enum.find(texts, &(&1 =~ "p=")) do
      %{kind: :dkim, name: name, value: value, state: :passes}
    else
      _no_key -> nil
    end
  end

  defp texts(name) do
    lookup = Application.get_env(:mishka_commerce, __MODULE__, [])[:lookup] || (&asked/1)
    lookup.(name)
  end

  defp asked(name) do
    case :inet_res.resolve(String.to_charlist(name), :in, :txt, timeout: @wait) do
      {:ok, message} ->
        for answer <- :inet_dns.msg(message, :anlist),
            :inet_dns.rr(answer, :type) == :txt,
            do: answer |> :inet_dns.rr(:data) |> IO.iodata_to_binary()

      {:error, :nxdomain} ->
        []

      {:error, {:nxdomain, _message}} ->
        []

      {:error, _no_answer} ->
        :error
    end
  end
end
