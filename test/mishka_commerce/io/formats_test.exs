# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Io.FormatsTest do
  @moduledoc "The built-in formats keep what they ask of a plugin."

  defmodule Csv do
    use MishkaCommerce.Test.IoFormatCase, plugin: MishkaCommerce.Io.Formats.Csv, async: true
  end

  defmodule Json do
    use MishkaCommerce.Test.IoFormatCase, plugin: MishkaCommerce.Io.Formats.Json, async: true
  end
end
