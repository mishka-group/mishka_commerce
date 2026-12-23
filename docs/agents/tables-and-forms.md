# Tables and forms: our look on mishka_gervaz

Every table and form is gervaz's (AGENTS.md, rule 6); what is ours is how it is drawn. Code: `lib/mishka_commerce_web/`:
`ui_adapter.ex` and `ui_adapter/`, `templates/`, `form_templates/`, `field_types/`, `shared/`. Decision: ADR 0018. How a
page is put together, and which template a page takes: [admin-pages.md](admin-pages.md). Current.

The page of every piece with sample rows is `dev/` (`/admin/dashboard/commerce-pieces/tables` in the test router): find the
nearest one there and copy its resource.

## Pick a piece

| You need | Use | Its options are in |
|---|---|---|
| a list | `Templates.Rows`; the other eight are in the table of `admin-pages.md` | `Templates.Parts` |
| cells typed in and saved together | `Templates.EditGrid`, with a row action `:edit_cells` | its moduledoc |
| cards in an order a person changes | `Templates.StepCards`, with a row action `:move` | its moduledoc |
| a row's one next step, a switch, a button that opens a form | `Templates.Actions.NextStep`, `Switch`, `Opens` | each moduledoc |
| a form on a page | `FormTemplates.Cards`; `Split` with a preview, `Read` to read, `Confirm` for a reason | each moduledoc |
| a form in a window or a drawer | `Shared.FormWindow` | its moduledoc |
| an amount, a rate, countries, conditions, a choice with pictures, a plugin's settings, a last look | `FieldTypes.Money`, `Rate`, `Countries`, `RuleRows`, `ChoiceCards`, `StructFields`, `Review` | each moduledoc |
| a pill, a glyph, a fact, a switch row | `UIAdapter.<piece>` | `UIAdapter.Pieces` |
| a state's colour and words | `Design` | its moduledoc |
| a weight or a distance in the store's unit, postcodes, prices from an amount on | `FieldTypes.Measure`, `Postcodes`, `PriceSteps` | each moduledoc |
| a number for each thing another field picked | `FieldTypes.UnitsEach` | its moduledoc |
| a price in words, a refusal in words | `Shared.Money.words/1`, `Shared.Refusal.sentence/1` | each moduledoc |

## A table names

    presentation: template, ui_adapter MishkaCommerceWeb.UIAdapter, template_options
    events: hooks MishkaCommerceWeb.Templates.Gate.Hooks

`keep_loaded_records true` for `EditGrid`, `GroupedList` and `StepCards`. A column says its place on a phone:
`extra %{phone: :title | :aside | :line | :pill | :hide}`.

- **A cell that can be wrong**: `check: {module, function}` in the grid's `template_options` is given
  `%{record:, changes:, seen:}` and the state, and answers `%{column => words}`. It runs on each change and before `save`,
  and one wrong cell stops the whole save (`Parts.Stock.List.check_count/2` is one). What `save` itself refuses does not
  stop the other rows.
- **A `static true` column's `render` is given only the fields in its `requires`**, not the record: name a calculation there too.
- **`fixed_filters` are read once**, as the table mounts. A switch that changes them changes the table's `id` too (the Stock log).
- **On a phone**: a second line is read whole (`truncate max-[980px]:whitespace-normal`), and what is pressed is 44 px high,
  by padding with the same negative margin where the row must not grow.
- **A row action with a line under its name**: `render &ProductRow.menu_item/3` and `ui extra %{note: fn -> ... end}`.
- After a page's own Undo, `Table.reorder(table, records)` draws the rows in the table's order.

## A form names

    presentation: template (one of ours), ui_adapter MishkaCommerceWeb.UIAdapter

- One `validate present(:field)` for each field: a list of them says "is required" on the filled ones too
  (`code_design_test.exs` stops it).
- A form with a switch between ways (`visible &by_postcode?/1`) names `submit Chosen.Submit`: what the chosen way hides is not
  sent and cannot refuse, and it is there again for who switches back.
- The store of a form comes from `Helpers.StoreField` and `Shared.StorePick`, which offer stores only.
- `FormWindow.attach/1` in `mount`, `FormWindow.open/1` on the button.
- A window that names its record takes the title as a function of it, `title={&gettext("Change {$name}", name: &1.name)}`: the
  page can show another record by the time it opens. Any other press on a record chosen on the page sends its id.
- A page with a secret form is `use Phoenix.LiveView, log: false`.

- **A whole number a person types** is `MishkaCommerceWeb.FieldTypes.Whole`, not `:number`: it takes "1,250" and Arabic digits,
  and keeps a wrong text in the box with a sentence that says what to type.

## What must stay true

- **Amounts of several currencies are never summed or put in one order.** On All stores a list by money goes currency by
  currency and says so (`Catalogue.ProductList`), and a total counts one currency and names the rest (`Offers.Figures`).
- **Who did it is `calculate :done_by`** over `MishkaCommerce.Resources.Calculations.DoneBy`, worded by `Shared.DoneBy`. Never load
  the user: the reader may not be allowed to see the account.
- **A template hides what gervaz's stock one hides** and asks `Templates.Gate` or `FormTemplates.Gates`, never a rule of its
  own; `gate_test.exs` and `gates_test.exs` compare. The resource's policies are the first lock.
- **How a piece looks is changed in the adapter**, once, never on a page.
- **What gervaz cannot do and others need goes to gervaz** (#19), and `FRICTION.md` has its row.

## Traps already met

- A row or a card drawn again without an `id` is another element to the browser and the keyboard is lost.
- `preload` of a table takes names only; a load of a load goes in the action: `prepare build(load: …)`.
- A column's `render` is given the value; the record comes with `static true` and `requires`.
- A key of a form's `defaults` is taken as the field of that name: call a list of choices `row_choices`, not `rows`.
- A row's menu is drawn only when `actions_layout` names it in `dropdown`; a page's own address keys stay only in
  `preserve_params`.
- `EditGrid` with a table that does not keep its records opens empty.
