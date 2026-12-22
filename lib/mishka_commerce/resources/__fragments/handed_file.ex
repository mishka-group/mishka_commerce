# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Fragments.HandedFile do
  @moduledoc """
  A file made as it is asked for, with no table: the resource names whose file it is and who may have it.

      use Ash.Resource, domain: MishkaCommerce, fragments: [MishkaCommerce.Resources.Fragments.HandedFile]

      actions do
        read :read do
          primary? true
          prepare {MishkaCommerce.Resources.Preparations.HandedFile, of: MyShop.Thing}
        end
      end
  """

  use Spark.Dsl.Fragment, of: Ash.Resource, authorizers: [Ash.Policy.Authorizer]

  multitenancy do
    strategy :context
    global? true
  end

  attributes do
    uuid_primary_key :id
    attribute :row, :term, writable?: false, sensitive?: true
  end
end
