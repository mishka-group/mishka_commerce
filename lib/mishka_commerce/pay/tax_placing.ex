# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Pay.TaxPlacing do
  @moduledoc """
  Brings a place of `MishkaCommerce.Pay.TaxRegistration` to where a person wants it at the store's tax service: started
  while it is `:starting`, ended while it is `:stopping`. It is the work of the job `:tend` alone, so no page waits for a
  provider, and a press that nobody heard the end of is finished by the next run.

  The service is asked what it has first. A place it collects in already is taken as it is, whoever registered it, and one
  it does not have is ended. So an answer that came too late, or never, registers nothing twice and leaves nothing behind.
  A place that is stopped while it is being registered waits until that request is over (`asked_at`), and is ended then.

  What is in the way is `trouble` of the place, by the names of `MishkaCommerce.Pay.Trouble`. What passes is tried again,
  after a minute at first and at most six hours apart. Anything else waits for a person.

  ## Telemetry

  `[:mishka_cms, :commerce_pay, :tax_place]`, `%{count: 1, tries: n}`, `%{site_id:, provider:, place_id:, outcome:}`: the
  outcome `:done`, `:later` or `:refused`.
  """

  alias MishkaCommerce.Pay.{Driving, Moves, TaxRegistration, Tenant, Trouble}

  @event [:mishka_cms, :commerce_pay, :tax_place]
  @longest_request 120
  @kinds %{"US" => "state_sales_tax"}

  @type outcome :: :done | :later | :refused

  @doc "Does what `place` still needs at the tax service."
  @spec run(TaxRegistration.t()) :: outcome()
  def run(%TaxRegistration{} = place) do
    Moves.outside!("a tax place")

    case place(place) do
      %{state: state, trouble: nil} = now when state in [:starting, :stopping] -> tried(now)
      %{state: state} = now when state in [:starting, :stopping] -> again(now)
      _nothing_to_do -> :done
    end
  end

  defp again(%{trouble: trouble} = place) do
    if Trouble.passes?(trouble), do: tried(place), else: :refused
  end

  defp tried(place) do
    answer =
      with {:ok, there} <- there(place, nil), do: brought(place, there)

    outcome = said(place, answer)

    :telemetry.execute(@event, %{count: 1, tries: place.tend_tries + 1}, %{
      site_id: place.site_id,
      provider: place.provider,
      place_id: place.id,
      outcome: outcome
    })

    outcome
  end

  defp there(place, from) do
    asked = [status: :active, limit: 100, after: from]

    with {:ok, page} <- MishkaPay.list_tax_registrations(place.provider, tenant(place), asked) do
      case {Enum.find(page.items, &same?(&1, place)), page.next} do
        {nil, nil} -> {:ok, nil}
        {nil, next} -> there(place, next)
        {registration, _next} -> {:ok, registration}
      end
    end
  end

  defp same?(%{status: :expired}, _place), do: false
  defp same?(%{id: ref}, %{provider_ref: ref}), do: true

  defp same?(registration, place),
    do: registration.country == place.country and registration.state == place.region

  defp brought(%{state: :starting}, %{id: ref}), do: {:started, ref}

  defp brought(%{state: :starting} = place, nil) do
    if asking(place), do: registered(place), else: :another_way
  end

  defp brought(%{state: :stopping} = place, nil),
    do: if(asked_now?(place), do: {:error, :no_answer}, else: :stopped)

  defp brought(%{state: :stopping} = place, %{id: ref}) do
    with {:ok, _ended} <- MishkaPay.expire_tax_registration(place.provider, ref, tenant(place)),
         do: :stopped
  end

  defp asked_now?(%{asked_at: nil}), do: false
  defp asked_now?(%{asked_at: at}), do: DateTime.diff(DateTime.utc_now(), at) < @longest_request

  defp asking(place) do
    locked(place, fn now ->
      if now.state == :starting, do: write(now, %{asked_at: DateTime.utc_now()})
    end)
  end

  defp registered(place) do
    case register(place) do
      {:ok, %{id: ref}} ->
        {:started, ref}

      {:error, error} ->
        if Trouble.certain?(error), do: refused(place, error), else: {:error, error}
    end
  end

  defp refused(place, error) do
    case there(place, nil) do
      {:ok, %{id: ref}} -> {:started, ref}
      {:ok, nil} -> {:never, error}
      {:error, _nobody_knows} -> {:error, :no_answer}
    end
  end

  defp register(%{country: country, region: region} = place) do
    attrs = %{
      provider: place.provider,
      tenant: tenant(place),
      country: country,
      type: Map.get(@kinds, country, "standard"),
      place_of_supply_scheme: :standard
    }

    attrs = if region, do: Map.put(attrs, :state, region), else: attrs

    with {:error, %MishkaPay.Errors.Invalid{}} <- MishkaPay.create_tax_registration(attrs),
         do: attrs |> Map.delete(:place_of_supply_scheme) |> MishkaPay.create_tax_registration()
  end

  defp said(place, answer) do
    locked(place, fn
      %{state: state} = now when state == place.state -> written(now, answer)
      now -> changed_meanwhile(now, answer)
    end)
  end

  defp written(place, {:started, ref}) do
    write(
      place,
      settled(%{state: :collecting, provider_ref: ref, started_at: DateTime.utc_now()})
    )

    :done
  end

  defp written(place, :stopped) do
    write(place, settled(%{state: :stopped, stopped_at: DateTime.utc_now()}))
    :done
  end

  defp written(place, {:never, error}), do: troubled(place, Trouble.of(error), %{asked_at: nil})
  defp written(place, {:error, error}), do: troubled(place, Trouble.of(error), %{})
  defp written(_place, :another_way), do: :later

  defp changed_meanwhile(place, {:started, ref}) do
    write(place, %{provider_ref: ref, asked_at: nil})
    :later
  end

  defp changed_meanwhile(place, {:never, _error}) do
    write(place, %{asked_at: nil})
    :later
  end

  defp changed_meanwhile(_place, _answer), do: :later

  defp settled(attrs),
    do: Map.merge(%{trouble: nil, tend_at: nil, tend_tries: 0, asked_at: nil}, attrs)

  defp troubled(place, trouble, more) do
    {outcome, next} =
      if Trouble.passes?(trouble) do
        tries = place.tend_tries + 1
        {:later, %{tend_at: Driving.next_at(tries), tend_tries: tries}}
      else
        {:refused, %{tend_at: nil, tend_tries: 0}}
      end

    write(place, next |> Map.merge(more) |> Map.put(:trouble, trouble))
    outcome
  end

  defp tenant(place), do: Tenant.name(place.site_id, place.key_set)

  defp write(place, attrs) do
    Ash.update!(place, attrs, action: :system_tended, tenant: place.site_id, authorize?: false)
  end

  defp locked(place, fun) do
    {:ok, {:said, answer}} =
      Ash.transaction(TaxRegistration, fn ->
        answer = place |> place(:for_update) |> fun.()
        {:said, answer}
      end)

    answer
  end

  defp place(%{id: id, site_id: site_id}, lock \\ nil) do
    Ash.get!(TaxRegistration, id,
      tenant: site_id,
      authorize?: false,
      not_found_error?: false,
      lock: lock
    )
  end
end
