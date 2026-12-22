# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.TimeZonesTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Helpers.TimeZones

  test "a time zone is said as people say it" do
    assert TimeZones.name("America/New_York") == "Eastern Time, New York"
    assert TimeZones.name("Europe/Berlin") == "Central European Time, Berlin"
    assert TimeZones.name("Etc/UTC") == "Coordinated Universal Time"
    assert TimeZones.name("Mars/Base") == "Mars/Base"
  end

  test "every zone can be picked, once, and keeps its IANA name" do
    zones = Enum.map(TimeZones.options(), &elem(&1, 1))

    assert "Etc/UTC" in zones and "Asia/Tehran" in zones
    assert zones == Enum.uniq(zones)
  end
end
