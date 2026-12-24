# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.CountedWordsTest do
  @moduledoc """
  A message that counts things gets the count as a number, and has its plural forms when it names what it counts. A count given as a
  text (`Localized.number/1`) leaves a translator nothing to match on, and Arabic has six forms.

  A weight, the size of a file, a distance, a percentage, the bounds of a field and an example of a number are amounts and not counts, so `@amounts` may be a text.
  """

  use ExUnit.Case, async: true

  @message ~r/gettext(\((?:[^()"]++|"(?:[^"\\]|\\.)*+"|(?1))*+\))/s
  @a_text ~r/(\w+):\s+(?:Localized|FlowWords)\.number\(/
  @amounts ~w(weight size far percent number least most min max)
  @nouns ~w(products variants orders codes days times minutes characters buyers photos options parts units decimals steps
            conditions values texts discounts countries rates batches items lines)

  test "a count is handed over as a number" do
    texts =
      for {path, call} <- messages(),
          [_whole, name] when name not in @amounts <- Regex.scan(@a_text, call),
          do: {path, name}

    assert texts == []
  end

  test "a message that names what it counts has its plural forms" do
    counted = Regex.compile!("\\{\\$\\w+\\}\\+? (?:\\w+ )?(?:#{Enum.join(@nouns, "|")})\\b")

    flat =
      for {path, call} <- messages(), call =~ counted, not (call =~ ".match"), do: {path, call}

    assert flat == []
  end

  test "the name of a store, which may be Kiln & Co., never stands before the point of a sentence" do
    ends = for {path, call} <- messages(), call =~ "{$store}.", do: {path, call}
    assert ends == []
  end

  defp messages do
    for path <- Path.wildcard("lib/**/*.{ex,heex}"),
        [call | _group] <- Regex.scan(@message, File.read!(path)),
        do: {path, call}
  end
end
