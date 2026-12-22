# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Resources.Fragments.EditedByPeople do
  @moduledoc """
  For a record two people may have open at once: a save made over a newer one is refused instead of writing
  over it. It is Ash's own optimistic lock (`optimistic_lock/1`): the record keeps a `version`, a save names
  the version it was opened with, and adds one to it.

  A resource turns it on with two lines, then `mix ash.codegen`:

      use Ash.Resource, fragments: [..., MishkaCommerce.Resources.Fragments.EditedByPeople], ...

      mishka_gervaz do
        form do
          hooks do
            on_error &MishkaCommerceWeb.FormTemplates.Meanwhile.on_error/2
          end
        end
      end

  The lock is on the actions a person saves a form with, `:update` and `:master_update`. Another update, such
  as a job's or a counter's, neither asks for the version nor moves it, so it never makes a person's save fail.
  An action of another name that people save with takes the same change itself:
  `change optimistic_lock(:version)`.
  """

  use Spark.Dsl.Fragment, of: Ash.Resource

  attributes do
    attribute :version, :integer do
      allow_nil? false
      default 1
      writable? false
      public? true

      description "Goes up by one with each save by a person, so a save over a newer one is refused."
    end
  end

  changes do
    change optimistic_lock(:version), on: [:update], where: action_is([:update, :master_update])
  end
end
