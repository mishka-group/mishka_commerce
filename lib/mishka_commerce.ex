# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce do
  @moduledoc """
  Mishka Commerce's Ash domain: a shop inside Mishka CMS, one install with many stores, each with
  its own payments. A store is a site of the CMS. The resources arrive with the stages of the plan.
  """

  use Ash.Domain, otp_app: :mishka_commerce

  resources do
  end
end
