# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Seed do
  @moduledoc """
  Commerce's rows of the installer's checklist (`"installer:seed"`, `MishkaCmsCore.Install.Seeds`):

    * `pages`, in development and production: sets each site up as a store, through the installer, so
      the site is recorded as having Commerce;
    * `samples`, in development only: the store's team and details, then each area's sample rows in
      the order of `MishkaCommerce.Areas.samples/0`. A production build answers `:dev_in_production` and writes
      nothing.

  The samples are the sample world's (`MishkaCommerce.Dev.Samples`): the part opens the store that
  belongs on the site, and gives it to each area. A site with none, and a stress run, is skipped.

  It appends one report under its own key and hands any other call on untouched.
  """

  use Gettext, backend: MishkaCmsCore.Gettext

  use MishkaInstaller.Event.Hook,
    event: "installer:seed",
    initial: %{
      priority: 60,
      extra: [
        %{
          id: "pages",
          label: gettext_noop("The shop"),
          summary: gettext_noop("The permissions and the store each site sells with"),
          envs: [:dev, :prod],
          default: true
        },
        %{
          id: "samples",
          label: gettext_noop("Sample shop"),
          summary:
            gettext_noop(
              "The people, details, products, buyers and orders of three sample stores"
            ),
          envs: [:dev],
          default: true
        }
      ]
    }

  alias MishkaCmsCore.Install.{Extensions, Seeds}
  alias MishkaCommerce.Areas
  alias MishkaCommerce.Dev.Samples

  @key "mishka_commerce"

  @impl true
  def call(%{key: @key, part: part, reports: reports} = payload),
    do: {:reply, %{payload | reports: reports ++ [run(part, payload)]}}

  def call(payload), do: {:reply, payload}

  defp run("pages", %{site_id: site_id} = payload) do
    case Extensions.install(site_id, @key, Map.get(payload, :answers, %{})) do
      {:ok, report} -> report
      {:error, reason} -> %{error: reason}
    end
  end

  defp run("samples", payload) do
    case Seeds.production_build?() do
      true -> %{error: :dev_in_production}
      false -> payload |> opened() |> samples()
    end
  end

  defp run(part, _payload), do: %{error: {:unknown_part, part}}

  defp opened(%{size: :stress}), do: :none
  defp opened(%{site_id: site_id} = payload), do: Samples.open(site_id, payload.progress)

  defp samples(:none), do: %{skipped: :no_sample_store}
  defp samples({:error, reason}), do: %{error: reason}

  defp samples({:ok, sample}),
    do: Map.new([{:store, sample.store.key} | Enum.map(Areas.samples(), &{&1, &1.run(sample)})])
end
