# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Helpers.TimeZonesTest do
  use MishkaCommerce.DataCase, async: true

  import MishkaCommerce.Test.World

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

  test "a moment is told on the clock of the store" do
    %{site: %{id: site_id}} = store(store(world(), :tea, time_zone: "Asia/Tokyo"))
    at = TimeZones.at(~U[2026-03-10 20:00:00Z], site_id)

    assert TimeZones.of(site_id) == "Asia/Tokyo"
    assert {DateTime.to_date(at), at.hour} == {~D[2026-03-11], 5}

    assert TimeZones.today(site_id) in [
             DateTime.to_date(DateTime.now!("Asia/Tokyo")),
             DateTime.to_date(DateTime.add(DateTime.now!("Asia/Tokyo"), -1, :minute))
           ]
  end
end
