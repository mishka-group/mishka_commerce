# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerceWeb.RoutesTest do
  use ExUnit.Case, async: true

  alias MishkaCommerceWeb.Routes

  @moduledoc """
  A page of the admin shows its lists and forms through mishka_gervaz. A page with neither stands in
  `@without` with its reason, and leaves it the day it gets one.
  """

  @gervaz [MishkaGervaz.Table.Web.Live, MishkaGervaz.Form.Web.Live]
  @without %{
    MishkaCommerceWeb.Live.Admin.Dashboard.Overview.Index =>
      "numbers and links to the lists, with no list of its own until the desks are built"
  }

  @doc false
  def mounts_gervaz?(module, seen \\ MapSet.new())

  def mounts_gervaz?(module, seen) do
    calls = calls(module)

    cond do
      MapSet.member?(seen, module) -> false
      Enum.any?(calls, &(&1 in @gervaz)) -> true
      true -> Enum.any?(ours(calls), &mounts_gervaz?(&1, MapSet.put(seen, module)))
    end
  end

  defp ours(calls),
    do: Enum.filter(calls, &String.starts_with?(inspect(&1), "MishkaCommerceWeb."))

  # Every module a compiled module names: its atoms, read from the beam.
  defp calls(module) do
    with {:module, ^module} <- Code.ensure_loaded(module),
         {^module, beam, _file} <- :code.get_object_code(module),
         {:ok, {^module, [atoms: atoms]}} <- :beam_lib.chunks(beam, [:atoms]) do
      for {_index, atom} <- atoms, atom != module, do: atom
    else
      _none -> []
    end
  end

  test "every admin page mounts a gervaz table or form, or says why it has none" do
    pages = pages()
    assert pages != []

    without = Enum.reject(pages, &mounts_gervaz?/1)
    assert without -- Map.keys(@without) == []

    assert Map.keys(@without) -- without == [],
           "a page that has a list or a form now leaves @without"
  end

  defp pages do
    for {:live, _path, module, _action} <- Routes.routes(:admin), uniq: true, do: module
  end

  test "a page that draws its own is found" do
    refute mounts_gervaz?(MishkaCommerceWeb.Design)
    assert mounts_gervaz?(MishkaCommerceWeb.Pieces.Tables)
  end
end
