# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCommerce.Credo.RenderAsync do
  @moduledoc """
  `render_async/2` waits for the tasks that run when it is called, and a page starts more when those are done, so a test
  that waits with it passes on a quiet machine and fails on a busy one. `MishkaCommerce.ConnCase.at_rest/1` waits until
  the page has nothing left to do.
  """

  use Credo.Check,
    base_priority: :high,
    category: :warning,
    explanations: [check: @moduledoc]

  alias Credo.{Code, IssueMeta}

  @impl true
  def run(%SourceFile{} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    source_file
    |> Code.prewalk(&found/2, [])
    |> Enum.map(fn line ->
      format_issue(issue_meta,
        message: "Wait for the page with at_rest(view) of MishkaCommerce.ConnCase.",
        trigger: "render_async",
        line_no: line
      )
    end)
  end

  defp found({:render_async, meta, args} = ast, lines) when is_list(args),
    do: {ast, [meta[:line] | lines]}

  defp found({{:., _dot, [_module, :render_async]}, meta, _args} = ast, lines),
    do: {ast, [meta[:line] | lines]}

  defp found(ast, lines), do: {ast, lines}
end
