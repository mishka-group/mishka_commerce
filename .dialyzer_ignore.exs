# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# Every exception names its file and warning, with its reason here.
#
# `MishkaCommerce.TestRouter` has no route yet, so Phoenix's own `match_route/4` always answers
# `:error` in it and Dialyzer reads the branch of a found route as dead. Delete the line with the
# first route.
[
  {"deps/phoenix/lib/phoenix/router.ex", :pattern_match}
]
