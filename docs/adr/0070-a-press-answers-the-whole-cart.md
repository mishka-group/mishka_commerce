# A press answers the whole cart

A buyer sees their cart in four places of one page: the lines, the sum, the code and the icon. They must never read two sums, in one tab or in two.

The cart is a row of the store, of a session (the hash of the CMS's visitor key, ADR 0002) or of an account. Whatever a buyer does is one call of
`MishkaCommerce.Carts`, which locks that row, writes, and answers the whole cart as it is then (`Carts.Shown`): amounts in words, sentences said, nothing
left to work out. The pressed block hands that one answer to the others by their names (`Carts.Blocks.refresh/3`), with no second read and no patch of the address.

- What a browser sends is a wish: a variant, a number, a key of a choice, what was typed. A price, a sum, a currency or an id of a cart in it is not read.
- The account's cart is found by the user and not by the customer, since who signs in is a customer of the store only once they order.
- A guest who signs in has their cart moved in one transaction. Lines both have keep the greater number, so two devices never double a cart. The row says for
  ever that it was moved, so a page opened before the sign-in is told that it is old and writes nothing.
- A cart whose money is on its way is over. The next press starts another.
- Selling stops while the page of the cart, the checkout or the thanks is not shown, which is read from memory. A page a seller took a block off stops nothing: they
  may have one of their own there. The site's check names it.

Refused: telling the other tabs of a press. Each press answers what is true, so an old tab is right again with its own next one, and a page of the shop would hold a
subscription for every visitor.
