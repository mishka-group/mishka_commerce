# Who keeps the storefront may show, stop and publish its pages

The CMS lets only who may write pages change one. The issue of the page Storefront (#38) gives its switches to who has
`commerce:storefront`, and a shop manager often has no right to write pages. So `MishkaCommerce.Storefront.Keeper` is asked for three acts:
to show or stop a page of the shop, to begin a page of rules from its text, and to publish it. They touch only pages whose `extra` says they
are of Commerce, in the person's own store. The words and the blocks of a page are changed in the page builder, which asks its own
permission as before, and its button is not drawn for who lacks it.
