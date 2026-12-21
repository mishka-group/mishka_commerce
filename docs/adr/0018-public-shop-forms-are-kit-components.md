# In the admin every table and form is mishka_gervaz's; a public shop form is a kit component

Every admin table and form of Commerce is declared in a resource's gervaz DSL and drawn through
Commerce's own UI adapter, table templates, form templates and field types; a test fails on
hand-written table, form or input markup under `lib/mishka_commerce_web/`. The public shop is the one
place this cannot hold today, so its forms (cart, checkout address and delivery, return request,
addresses, "tell me when it is back") are kit components whose inputs are the site kit's own form
components, each calling one Ash action as the visitor with a guarded_struct input.

Why gervaz cannot serve a public page today, from the code:

- A public page's blocks are kit components kept as rows of HEEx text and compiled at run time. The
  page's CSS is found by walking `component_name="..."` in templates, and a
  `<.live_component module={...}>` call is not such an edge, so what it draws would be unstyled on a
  real site (`mishka_cms_core/lib/mishka_cms_core/runtime/live_view_helpers.ex:373-381`).
- A gervaz form is the LiveComponent `MishkaGervaz.Form.Web.Live`, drawn through a UI adapter of
  admin components and classes (`mishka_gervaz/lib/mishka_gervaz/form/web/live.ex`).
- The only public forms in a sibling, the blog's comments and search, are written in the block's
  template (`mishka_blog/priv/cms_ui_kits/mishka_blog.json:1191,2646`).

Status: decided by default, owner may change.

## Considered options

- A public LiveView that mounts gervaz forms. Refused by the plan: a public page is never a LiveView
  of the extension (#1).
- A gervaz adapter that draws with kit components, and a core change so a kit block may hold a
  LiveComponent with its CSS found. Possible later, in gervaz and the core, for every extension; it
  is not a small change and no shop page waits on it.

## Consequences

Two checks instead of one: the admin test on `lib/`, and a check on `priv/kit_src/` that fails on an
input that is not a kit component. If gervaz gains a public renderer, the kit blocks' forms move to
it and this ADR is replaced.
