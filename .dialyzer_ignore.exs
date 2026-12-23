# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_commerce/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# Every exception names its file and warning, with its reason here.
[
  # A right code gives its try back: Hammer counts by any number, and its type names only those above nothing.
  {"lib/mishka_commerce/offers/guesses.ex", :call},
  {"lib/mishka_commerce/offers/guesses.ex", :no_return},
  # Asked of gervaz only where it has it. Goes with gervaz 0.0.17.
  {"lib/mishka_commerce_web/ui_adapter.ex", :call_to_missing},
  # gervaz's own save, copied into these modules, asks whether the form is there. By then it is.
  {"lib/mishka_commerce_web/parts/catalogue/editor/submit.ex", :guard_fail},
  {"lib/mishka_commerce_web/form_templates/chosen.ex", :guard_fail}
]
