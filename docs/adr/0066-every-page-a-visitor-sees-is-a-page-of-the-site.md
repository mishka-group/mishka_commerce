# Every page a visitor sees is a page of the site

The pages behind the links of an email were drawn by a module of ours: their HTML, their colours and their order were code, and a seller could
change none of it. mishka_blog and mishka_document have no such page, and the owner decided that Commerce has none either (2026-12-23).

A page a visitor sees is a page of the CMS, whatever it shows. Commerce brings it as rows: its path, and blocks of the kit a seller moves in
the page builder. It is found by the `record` in its `extra` and never by its path (ADR 0039). What it shows is handed to it by a plugin on
`runtime:page:source`.

An address of our own may answer with four things, and with no page: a press (a `POST`, then a `303` to a page), a hop to a provider or back, a
link of an email sent before (a `302` to its page), and a file or an answer to a program. `visitor_pages_test.exs` holds the list, each with
its reason, and refuses a LiveView route and a controller that draws.

A page opened by a key of its own (an order, paying it, stopping the emails, confirming an address):

- The key is a capture of the path and is called `:token`, as in the core's own pages and in every Mishka route that holds a secret: by that name
  the host keeps the address out of its log. It is all there is to prove, so nothing of who is signed in is read and
  no name or address is shown.
- A `GET` changes nothing, since scanners open every link. A press is a plain form, so it works with no script and no socket.
- A key of no order is the 404 of the site. A key nobody has on the other two reads as one that worked.
- The headers say it is kept nowhere, sent nowhere and in no index, and the scripts the site has for every page are left out.

Refused: a dead link as a block of its own on the page. It would answer 200, a seller could remove it, and the runtime has its own way to say that
an address names nothing.

What follows: a seller may stop such a page. Its links then lead to the front of the shop, and no email that must be stoppable goes out
while the page that stops it is not shown.
