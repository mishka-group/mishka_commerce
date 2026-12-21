# A guest's cart is found by a visitor key the core keeps in the session

A shop page is a CMS page whose blocks know only `current_user`, the page and its params
(`mishka_cms_core/lib/mishka_cms_core/runtime/page_source.ex`), so a block cannot tell one guest from
another. We ask the core for one generic thing, a random visitor key kept in the session and handed
to a page's blocks, and Commerce stores only its hash on the cart. The cart's id or token is never in
an address, in markup or in browser storage, and cart events take the key from the server's assigns,
never from the browser.

## Considered options

- A cart token in `localStorage`, pushed by a JS hook. Refused: any script on the page can read it,
  and `Phoenix.LiveView.JS` cannot do it, so it needs a hook.
- A cart token in the address. Refused: it leaks through history, referrers and shared links.
- A cookie set by a `:public` controller of ours, with the cart drawn by a fetch. Refused: two ways
  to draw one block, and still nothing a block can read.
- A public LiveView of our own. Refused by the plan (#1).

## Consequences

The guest cart needs the core change. Against a core without it, a guest is asked to sign in before
buying and a signed-in buyer's cart works.
