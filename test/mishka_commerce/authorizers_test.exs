# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.AuthorizersTest do
  use ExUnit.Case, async: true

  alias MishkaCommerce.Test.OpenResource
  alias Mix.Tasks.MishkaCommerce.Authorizers

  test "it names an undecided action, an admin's one with no fence and a bypass for people" do
    name = inspect(OpenResource)

    assert Enum.sort(Authorizers.findings(OpenResource)) == [
             "#{name} has a bypass for people",
             "#{name}.count_all is not kept to the actor's store",
             "#{name}.destroy is not kept to the actor's store",
             "#{name}.public_list is decided by no policy",
             "#{name}.read is not kept to the actor's store"
           ]
  end

  test "no resource of the domain is open" do
    assert MishkaCommerce |> Ash.Domain.Info.resources() |> Enum.flat_map(&Authorizers.findings/1) ==
             []
  end
end
