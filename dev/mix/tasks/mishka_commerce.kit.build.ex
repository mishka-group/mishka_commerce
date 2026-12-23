# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule Mix.Tasks.MishkaCommerce.Kit.Build do
  @shortdoc "Makes the kit bundle of the shop from priv/kit_src"
  @moduledoc """
  #{@shortdoc}

      mix mishka_commerce.kit.build

  Writes `priv/cms_ui_kits/mishka_commerce.json` (`MishkaCommerce.KitSource`). Run it after every change under `priv/kit_src/`: a
  test fails while the two differ.
  """

  use Igniter.Mix.Task

  alias MishkaCommerce.KitSource

  @bundle "priv/cms_ui_kits/mishka_commerce.json"

  @impl Igniter.Mix.Task
  def info(_argv, _task),
    do: %Igniter.Mix.Task.Info{group: :mishka_commerce, schema: [from: :string]}

  @impl Igniter.Mix.Task
  def igniter(igniter) do
    folder = igniter.args.options[:from] || "priv/kit_src"
    Igniter.create_or_update_file(igniter, @bundle, KitSource.bundle(folder), &same(&1, folder))
  end

  defp same(source, folder), do: Rewrite.Source.update(source, :content, KitSource.bundle(folder))
end
