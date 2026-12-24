# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Extend.Validations.Room do
  @moduledoc "Refuses a webhook more than the store may have, its setting `commerce.extend.webhooks`. A removed one does not count."

  use Ash.Resource.Validation

  use Gettext, backend: MishkaCmsCore.Gettext

  alias MishkaCommerce.Extend.Webhook
  alias MishkaCommerce.Settings

  @most "commerce.extend.webhooks"

  @impl true
  def validate(%{tenant: site_id}, _opts, _context) when is_binary(site_id) do
    most = Settings.get(@most, site_id)

    if Ash.count!(Webhook, tenant: site_id, authorize?: false) < most do
      :ok
    else
      {:error,
       field: :secret_url,
       message:
         dgettext(
           "errors",
           ".input {$count :number}\n.match $count\none {{This store may have {$count} webhook. Remove it first, or raise the number in the settings.}}\n* {{This store may have {$count} webhooks. Remove one first, or raise the number in the settings.}}",
           count: most
         )}
    end
  end

  def validate(_changeset, _opts, _context), do: :ok
end
