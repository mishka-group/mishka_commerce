# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.Pieces.Domain do
  @moduledoc "The domain of the pieces page's sample resources."

  use Ash.Domain, otp_app: :mishka_commerce, validate_config_inclusion?: false

  resources do
    allow_unregistered? true
  end
end
