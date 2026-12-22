# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Samples.Settings do
  @moduledoc "A sample plugin's settings, one field of each kind `StructFields` draws."

  use GuardedStruct

  guardedstruct do
    field :url, String.t(),
      enforce: true,
      derives: "sanitize(trim) validate(string, not_empty, max_len=120, regex=^https://)"

    field :api_key, String.t(), enforce: true, derives: "validate(string, not_empty)"
    field :signing_secret, String.t(), derives: "validate(string, max_len=40)"
    field :days, integer(), default: 3, derives: "validate(integer, min_len=1, max_len=60)"
    field :loud, boolean(), default: false, derives: "validate(boolean)"
    field :every, String.t(), default: "day", derives: "validate(enum=String[day::week])"
    field :tags, list(String.t()), derives: "validate(list)"
  end

  def words do
    %{
      url: %{label: "Address", help: "Where to send."},
      days: %{unit: "days"},
      every: %{choices: %{"day" => "Every day", "week" => "Every week"}}
    }
  end
end
