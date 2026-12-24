# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.Domain do
  @moduledoc """
  The io area's part of the domain (`MishkaCommerce`): the runs that take rows out and bring them in, what was wrong with a row, and the
  parts of a file, which no person reads.
  """

  use Spark.Dsl.Fragment, of: Ash.Domain

  resources do
    resource MishkaCommerce.Io.Run do
      define :list_runs, action: :read
      define :get_run, action: :read, get_by: [:id]
      define :start_run, action: :start
      define :stop_run, action: :stop
      define :go_on_with_run, action: :go_on
      define :run_for_real, action: :for_real
    end

    resource MishkaCommerce.Io.Problem do
      define :list_run_problems, action: :read
    end

    resource MishkaCommerce.Io.FilePart
  end
end
