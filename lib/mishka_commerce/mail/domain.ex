# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Mail.Domain do
  @moduledoc """
  The mail area's part of the domain (`MishkaCommerce`): its resources and their code interface. What sends an email is in
  `MishkaCommerce.Mail`, and what a page changes of one in `MishkaCommerce.Mail.Templates`.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Mail.EmailTemplate do
      define :open_email, action: :open
      define :switch_email, action: :switch
      define :write_email, action: :write
      define :reset_email, action: :reset
    end

    resource MishkaCommerce.Mail.Letter do
      define :list_letters, action: :read
      define :get_letter, action: :read, get_by: [:id], not_found_error?: false

      define :send_letter_again,
        action: :again,
        default_options: [return_skipped_upsert?: true]

      define :try_email, action: :try_out
      define :heard_of_letter, action: :system_heard
    end

    resource MishkaCommerce.Mail.EmailRow
    resource MishkaCommerce.Mail.EmailText
    resource MishkaCommerce.Mail.SenderForm
    resource MishkaCommerce.Mail.TestAddressForm
  end
end
