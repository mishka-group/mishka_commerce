Research 2 of 5: what mishka_gervaz can build.

# Gervaz capability map (mishka_gervaz mix.exs 0.0.13; CHANGELOG head is 0.0.14)

Sources: usage-rules/*, lib/ (checked where docs were unclear), mishka_blog, mishka_document, mishka_cms_core, mishka_file_seller.

## 1. Tables
**Built in**
- Columns (`column`, `auto_columns`): `ui.type` with renderers: text, boolean, number, date, datetime, uuid, array, badge, bars, tags, avatars, link, site. Also `source` (relation, merged fields), `format`, `render`, `static`+`requires`, `sortable`, `default_sort`, `position`, `visible fn state`. Types :currency/:percentage/:progress/:image/:json/:custom are accepted but have NO renderer; use own `render` or a `ColumnType` module. The adapter has `cell_stats` and `cell_stacked` helpers.
- Filters: `:text` (multi-field search, `fields:`), `:select`, `:boolean`, `:number`, `:date`, `:date_range`, `:relation` (modes static/load_more/search/search_multi, searchable and paged), `:tabs` (status tabs or segments with lazy counts, in URL), custom `FilterType`. `depends_on` cascade, `filter_groups` (collapsible panels), `filter_mode` :inline/:sidebar/:modal/:drawer. Search = a `:text` filter, not a column flag.
- Sort: header sort + `default_sort` list. Pagination: `:numbered`, `:load_more`, `:infinite`, page-size selector, keyset load more, load earlier, "Showing 1-40 of N", `show_total` costs a COUNT.
- Rows via LiveView streams, read async page by page; skeleton rows while reading; arrival highlight.
- Row actions: link, event, edit, destroy, update, unarchive, permanent_destroy, row_click, accordion, modal, drawer (`open: :form` or a record view), custom `ActionType`, dropdown, `actions_layout`, `confirm` (browser or typed-answer question window). Row path (whole row link), per-row class, `row override`.
- Bulk actions: event/destroy/update/unarchive/permanent_destroy/function handler; select-all via `:all`/`{:all_except, ids}`; `{count}` in confirm.
- Expandable row: `:accordion` action + `on_expand` hook; the PAGE must `send_update(expanded_html: ...)`.
- Views: `view :name` = other columns + base filter + own empty state (picked per mount). Archive toggle (AshArchival). Notices (many positions, `bind_to`), header/footer, `empty_state` (with CTA link), `error_state` (Retry).
- Realtime: PubSub `realtime` (+`also` other resources, `slide_in`, `touch/2`, `reorder/2`); page calls `Realtime.attach`. Timer `refresh` (page must forward `:gervaz_refresh`). `url_sync` (filters/sort/page/search/template), master/tenant tuples, `restricted`, `:site` column, `Toast`.
- Templates shipped: `Table` (grid >=980px, cards below) and `MediaGallery` (cards). `switchable_templates` + switcher; `keep_loaded_records` for grouped templates.

**Does NOT exist (or is declared but not wired)**
- Export (column `export`, `features :export`): not wired. No inline edit, no drag reorder UI (`features :reorder/:inline_edit` not rendered). No kanban/lane template. No user-saved views (a `view` is code-defined). Column `searchable`/`filterable`, filter `presets`, table `responsive` block: not wired. No built-in detail page, charts, stat cards.

## 2. Forms
- Field types: text, password, textarea, number, checkbox, toggle, date, datetime, range, select, multi_select, combobox, relation, json, nested, key_map, key_list, array_of_maps, string_list, file, upload, hidden, choice_cards, segmented, or a `FieldType` module. Type inferred from the Ash attribute. `ui`: prefix/suffix, description, note, span, rows, debounce. `min`/`max` (Decimal-safe).
- Layout (`layout mode`): `:standard` | `:wizard` | `:tabs`; `columns` 1-4; `groups` (collapsible, own columns); `header/footer/notice` (`bind_to`, `only_steps`).
- Wizard: `step` = list of groups; `navigation :sequential` (Back/Next); `:tabs` allows `:free`. Validation per step: Next validates the whole form, shows only that step's errors, and `can_advance?/2` in `StepHandler` can block. A failed final save jumps to the first step with an error. `save true` on a step saves on Next (create, then update) = a real draft; page gets `{:form_saved, mode, record}`. Page can pass `navigation`, `step`, `notify_step` (step in URL) and fill a step with its own markup via `:in_step` slot.
- NOT wired: step `summary true` (flag is verified but no template/handler reads it, so a review step is plain groups plus your own markup); step `action/on_enter/before_leave/after_leave`; `layout persistence` (:ets/:client_token, no reader found in lib/form/web); `features` (incl. `:autosave`); `responsive`. No autosave. Draft = `save true` only.
- Repeaters: `:key_list` (rows, `row_label`), `:nested` (embedded resource or `{:array,:map}` with `nested_field`), `:array_of_maps`, `:string_list`. NOT found: an inline sub-form for a has_many record with its own actions; the pattern used is a page-owned table/markup in an `:in_step` slot (file_seller).
- Relations: single/multi picker, searchable, paged, `depends_on` (cascade empties children), `load`, `derive_value`, `value_field`.
- Conditional: `visible fn state`, `show_on :create|:update`, `restricted`, `readonly`, `disabled`.
- Uploads: `uploads do upload ... end` (accept, max_entries, max_file_size, external/S3, writer, `existing` files, dropzone/file_input).
- Modes: create and update only; no read-only view mode (only per-field `readonly`; `access` can close a mode). Submit: create/update/cancel/discard buttons, `confirm` question window, `submit_alternatives`, `hidden_fields`+`defaults`, dirty notice (`notify_dirty`), failure focus.
- Placement: full page, or inside the adapter panels `drawer`, `sheet`, `window` (JS-driven), or a table `:drawer` row action with `open: :form`.

## 3. Customization / override (lowest layer first)
1. DSL options. 2. `render`/`format` on one column/field/header/footer. 3. Custom type module (ColumnType, FilterType, ActionType, FieldType), passed directly. 4. UI adapter (`use MishkaGervaz.Behaviours.UIAdapter, fallback:`; 70+ components, one adapter for table AND form; per-component override; CMS core ships `MishkaCmsCoreWeb.UIAdapters.Admin`). 5. Template (`use ...Table.Behaviours.Template` or `Form.Behaviours.Template`; must keep root `id`, call `Shared.render_overlays`). CMS core examples: `ActivityTimeline` (timeline), `DraftList`, `NotificationCard`, blog `PostCard` (cards, switchable with table). 6. Builders/handlers/loaders (`state`, `data_loader`, `events` blocks, `super` works). Hooks: table (`on_load`, `before_/after_row_action`, `override_row_action`, `on_realtime`...) and form (`before_save`, `after_save`, JS hooks...).
- Site-level: domain `mishka_gervaz` block sets defaults every resource inherits, resource wins per key (ui_adapter, template, pagination, actions, theme, submit labels). `navigation menu_group` builds sidebar groups. Mount-time assigns (`view`, `template`, `hidden_fields`, `defaults`, slots `rail`, `before_table`, `filter_actions`, `table_footer`, `:body`, `:in_step`).

## 4. Dashboards / stat cards / charts / detail pages
Not in gervaz. Blog home (KPI cards, calendar, activity) and analytics (charts, tabs) are custom LiveViews using core components (`ActivityFeed`, `CardChrome`) and `start_async` reads. File seller order/product detail and settings (6 tabs) are custom LiveViews too. Gervaz supplies only the parts: table and form components, `skeleton`, `toast`, drawer/window, `question`, `search_select`, `cell_stats`. A "detail page" = custom LiveView that mounts gervaz tables/forms in slots.

## 5. Screen shape -> gervaz shape
| Screen | Shape |
|---|---|
| List page | Built-in (table + filters + tabs filter + bulk + drawer) |
| List with cards/gallery | Built-in template (MediaGallery) or custom template (PostCard pattern) |
| One-record detail with tabs | Fully custom LiveView; edit part = gervaz form `:tabs`; related lists = gervaz tables in the page |
| Settings page with switches | Form built-in (`:toggle` with `note`, `:key_map`, `:choice_cards`); multi-tab shared Save = custom page (file_seller) |
| Wizard (multi-step create) | Built-in (`:wizard`, `save true`, per-step errors); summary/review step = your markup via `:in_step` |
| Kanban / lanes | Fully custom (no lane template) |
| Dashboard with widgets | Fully custom LiveView |
| Live stream / timeline | Built-in with a custom template (ActivityTimeline) + realtime |
| Editor with variants matrix | `:key_list`/`:nested` rows for simple matrices; real matrix (price x variant grid) = custom `FieldType` or `:in_step` markup |

## 6. Gotchas
- Rows only through streams; reads async, one page at a time; counts are lazy tasks. A grouped template needs `keep_loaded_records` (memory cost).
- Checkboxes appear only when a bulk action is visible (not from `selectable`).
- Long lists: use `:relation` with `mode :search`/`:search_multi`/`:load_more` (a static one loads everything and its read action must not require pagination). `:select mode :search` for countries etc.
- Every table needs `identity` (name+route), `read` (and `get`/`destroy` as used); form needs create+update+read; every non-virtual field must be a real attribute; relation read actions must not require pagination.
- Predicate arity differs: row action `visible` takes (record, state); everything else (state).
- `show_total` runs a COUNT; set false where the data layer cannot count.
- Master/tenant: give `{master, tenant}` action tuples and declare `master_check` (table has no fallback). Site picker in the top bar is core's `AdminSite` on_mount, not gervaz.
- Page must wire: `Realtime.attach`, `:gervaz_refresh`, `{:put_flash,...}`, `{:form_saved,...}`, `UrlSync.decode`. Close modals with js hooks OR parent messages, not both.
- Never `String.to_atom`; use `dgettext` labels; no Tailwind-only invented options ("an option not listed does not exist").
