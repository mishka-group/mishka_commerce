Needs: what mishka_gervaz must add for this design
---
Part of #1, a step of #4.

The admin is built with mishka_gervaz. The design uses it as it is wherever it can; each page issue names its shape (table, form in standard, tabs or wizard mode, custom template). These parts are not in gervaz today. They are useful to every extension, so they go into gervaz itself, each as its own issue there with example code, the workaround used until then and one "Done when". Nothing private is named in that public repo.

## What is asked

- [ ] **Saved views.** A person keeps the filters set now under a name, for themselves or for every admin of the store. Today a view is written in code. Used on Orders, Products, Stock, Customers, Returns, Discounts, Carts, Reports.
- [ ] **Export of the rows.** A table hands the rows the filters show, or the ticked ones, to an export function of the host. Used on every list.
- [ ] **Edit in the row.** A number or a switch is changed in the list and saved by one action (stock, price; the bulk edit grid of Products).
- [ ] **Drag to reorder.** Rows or cards keep an order a person sets (a collection by hand, the order flow).
- [ ] **A lanes template.** The same rows grouped in columns by a field, moved between columns by an action (Fulfilment).
- [ ] **A review step in a wizard.** The last step shows what will be saved.
- [ ] **A read mode of a form.** A record shown with the form's groups and no inputs (detail pages).
- [ ] **Head cards.** A row of numbers above a table from the same query.

## Until then
A custom template or component in Commerce, written so it can be dropped when gervaz has the part.

## Done when
- [ ] Each part has its issue in mishka_gervaz, linked here.
- [ ] Each page issue that waits for a part names it under "Depends on".
