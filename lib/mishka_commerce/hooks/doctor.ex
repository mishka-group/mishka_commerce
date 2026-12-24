# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Hooks.Doctor do
  @moduledoc """
  Commerce's checks in the CMS's "check and repair" window (`"doctor:checks"`,
  `MishkaCmsCore.Install.DoctorChecks`): that the site has its store profile, which every amount and
  every order number is read from, that the numbers of its stock add up
  (`MishkaCommerce.Stock.Check`), that each product keeps what its variants come to
  (`MishkaCommerce.Catalogue.OnSale`), that nobody is two customers by the spelling of their email
  (`MishkaCommerce.Buyers.Spellings`), and that the pages of its shop are there (`MishkaCommerce.Storefront.Pages`). The
  repair of the first makes it again (`MishkaCommerce.Provision`), that of the second believes the shelf and writes a line for
  the difference, that of the third works them out again, that of the emails writes them one way and leaves a merge to the
  seller, and that of the last makes the page again. A block of buying that a page lacks is named, and our page is offered as a draft beside theirs:
  they may have one of their own in its place, so a page of a seller is never written over.
  """

  use Gettext, backend: MishkaCmsCore.Gettext
  use MishkaInstaller.Event.Hook, event: "doctor:checks", initial: %{priority: 60}

  alias MishkaCommerce.Buyers.{Helpers, Spellings}
  alias MishkaCommerce.Catalogue.OnSale
  alias MishkaCommerce.Provision
  alias MishkaCommerce.Stock.Check
  alias MishkaCommerce.Store.StoreProfile
  alias MishkaCommerce.Storefront.Pages

  @impl true
  def call(%{app: :mishka_commerce, checks: checks} = data),
    do:
      {:reply,
       %{data | checks: checks ++ [profile(), stock(), on_sale(), mailboxes(), pages(), buying()]}}

  def call(data), do: {:reply, data}

  defp profile do
    %{
      id: "store_profile",
      label: gettext("The store's details"),
      permission: Provision.required(),
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &check/2,
      repair: %{label: gettext("Make them again"), run: &repair/3}
    }
  end

  defp pages do
    %{
      id: "shop_pages",
      label: gettext("The pages of the shop"),
      permission: "admin:dashboard:commerce:storefront",
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &are_there/2,
      repair: %{label: gettext("Make it again"), run: &again/3}
    }
  end

  defp buying do
    %{
      id: "shop_buying",
      label: gettext("What a buyer needs to pay"),
      permission: "admin:dashboard:commerce:storefront",
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &complete/2,
      repair: %{label: gettext("Make drafts with what is missing"), run: &drafted/3}
    }
  end

  defp stock do
    %{
      id: "stock_adds_up",
      label: gettext("The numbers of the stock"),
      permission: "admin:dashboard:commerce:stock",
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &add_up/2,
      repair: %{label: gettext("Set them right"), run: &mend/3}
    }
  end

  defp are_there(site_id, _actor) do
    case Enum.filter(Pages.all(site_id), &is_nil(&1.page)) do
      [] -> :ok
      missing -> {:problems, Enum.map(missing, &gone/1)}
    end
  end

  defp complete(site_id, _actor) do
    case Pages.incomplete(site_id) do
      [] -> :ok
      lacks -> {:problems, Enum.map(lacks, &lacking/1)}
    end
  end

  defp lacking(%{record: record} = page) do
    %{
      id: record,
      text:
        Pages.lacks(page) <>
          " " <>
          gettext(
            "If you do not have one of your own there, take ours: your page stays as it is until you publish the draft."
          ),
      repair: gettext("Make a draft with it")
    }
  end

  defp drafted(site_id, actor, problem) do
    records =
      if problem, do: [problem.id], else: Enum.map(Pages.incomplete(site_id), & &1.record)

    if Enum.all?(records, &match?({:ok, _draft}, Pages.draft(actor, site_id, &1))),
      do: {:ok, Pages.draft_said()},
      else: {:error, gettext("The draft could not be made. Try again.")}
  end

  defp gone(%{title: title, record: record}) do
    %{
      id: record,
      text: gettext("The page {$page} is not there, so visitors cannot find it.", page: title),
      repair: gettext("Make it again")
    }
  end

  defp again(site_id, actor, problem) do
    records = if problem, do: [problem.id], else: Enum.map(Pages.kinds(), & &1.record)

    if Enum.all?(records, &back?(Pages.again(actor, site_id, &1))),
      do: {:ok, gettext("The pages of the shop are there. Visitors see them now.")},
      else: {:error, gettext("The page could not be made again. Try again.")}
  end

  defp back?({:ok, _page}), do: true
  defp back?({:error, :there}), do: true
  defp back?({:error, _error}), do: false

  defp add_up(site_id, _actor) do
    case Check.drift(site_id) do
      [] -> :ok
      drifts -> {:problems, Enum.map(drifts, &off/1)}
    end
  end

  defp off(%{level: level}) do
    %{
      id: level.id,
      text: gettext("The stock of {$sku} is not what its log comes to.", sku: level.variant.sku),
      repair: gettext("Set it right")
    }
  end

  defp mend(site_id, actor, _problem) do
    case Check.mend(site_id, actor) do
      {:ok, _count} -> {:ok, gettext("The numbers add up again. The log has a line for each.")}
      {:error, _reason} -> {:error, gettext("The numbers could not be set right. Try again.")}
    end
  end

  defp on_sale do
    %{
      id: "on_sale",
      label: gettext("What products say of their stock and price"),
      permission: "admin:dashboard:commerce:catalogue",
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &true_to_stock/2,
      repair: %{label: gettext("Work them out again"), run: &worked_out/3}
    }
  end

  defp true_to_stock(site_id, _actor) do
    case OnSale.off(site_id) do
      [] -> :ok
      products -> {:problems, [stale(length(products))]}
    end
  end

  defp stale(count) do
    %{
      id: "stale",
      text:
        gettext(
          """
          .input {$count :number}
          .match $count
          one {{{$count} product says something else than its variants come to.}}
          *   {{{$count} products say something else than their variants come to.}}\
          """,
          count: count
        ),
      repair: gettext("Work them out again")
    }
  end

  defp worked_out(site_id, _actor, _problem) do
    OnSale.mend(site_id)
    {:ok, gettext("Every product says what its variants come to again.")}
  end

  defp mailboxes do
    %{
      id: "one_mailbox",
      label: gettext("One customer for each mailbox"),
      permission: "admin:dashboard:commerce:customer",
      group: gettext("Commerce"),
      group_id: "commerce",
      run: &one_mailbox/2,
      repair: %{label: gettext("Write the emails one way"), run: &respell/3}
    }
  end

  defp one_mailbox(site_id, _actor) do
    case respellable(Spellings.left(site_id)) ++ Enum.map(Spellings.twins(site_id), &twins/1) do
      [] -> :ok
      problems -> {:problems, problems}
    end
  end

  defp respellable(0), do: []

  defp respellable(count) do
    text =
      gettext(
        """
        .input {$count :number}
        .match $count
        one {{{$count} customer has an email whose domain is written the older way.}}
        *   {{{$count} customers have an email whose domain is written the older way.}}\
        """,
        count: count
      )

    [%{id: "older", text: text, repair: gettext("Write them one way")}]
  end

  defp twins({older, kept}) do
    %{
      id: older.id,
      text:
        gettext(
          "{$one} and {$other} have one mailbox, {$email}, written in two ways. Tick both under Customers and merge them.",
          one: older.name,
          other: kept.name,
          email: Helpers.readable(kept.email)
        ),
      repair: nil
    }
  end

  defp respell(site_id, _actor, _problem) do
    Spellings.mend(site_id)

    {:ok,
     gettext("Every email is written one way. Two customers of one mailbox are yours to merge.")}
  end

  # The window asks for the site's own permission, which its holder may have without the shop's, so
  # the check looks for the row itself.
  defp check(site_id, _actor) do
    if Ash.exists?(StoreProfile, tenant: site_id, authorize?: false) do
      :ok
    else
      {:problems,
       [
         %{
           id: "missing",
           text: gettext("This site has no store details, so it cannot sell."),
           repair: gettext("Make them")
         }
       ]}
    end
  end

  defp repair(site_id, actor, _problem) do
    with {:ok, _report} <- Provision.ensure!(site_id, %{}, actor: actor),
         do: {:ok, gettext("The store has its details again. Check them in Settings.")}
  end
end
