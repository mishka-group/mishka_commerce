# A try to pay is named by what is asked

A buyer presses to pay twice, in two tabs, or again after the connection was lost. It has to be one order, one hold and one page at the provider.

The press sends the way to pay and `seen`, a short name for the sum the page showed and all it is made of. The server prices the cart from nothing. When that comes to
another name, it stops, shows the new sum and asks for one more press: nobody pays a sum they did not read. Then, with the cart locked, the units are held
and the try is named by the version of the cart, the way and `seen`. The same name is the same attempt of ADR 0020 with the same number, so the provider is asked
for the same page. Another name is the next number, and ends the attempt before it.

The hold lasts five minutes longer than the page of the provider, which stands 35 minutes at least since Stripe takes no less than 30: what can still be paid is still
there. Every change of the cart, and turning back at the provider, gives the units back.

Refused: a key the browser makes for each press. Two tabs would make two.
