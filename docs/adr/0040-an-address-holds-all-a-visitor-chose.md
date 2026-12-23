# The address holds all a visitor chose, and a list works without JavaScript

The words of a search, the filters, the sort, the page and the currency stand in the address (`?q=mug&max=40&currency=EUR`). A form
of a list is a plain `GET`. So a list is shared, found by a search engine, gone back to, and works with no JavaScript and with no
socket. No page of the shop is a LiveView of ours.

The currency was first planned as a cookie. A page kept by a cache would then show one visitor's prices to another, and a link sent
to a friend would show other prices than the sender saw. A search engine reads the address with no currency as the page.

An unknown parameter is not read and a value that makes no sense is left out. An address that fails, or that answers otherwise for a
hidden field, tells a stranger what is there.
