# A block of a plugin is a kind, and falls silent when it is off

`commerce:storefront:blocks` was first a place, as the parts of admin pages are (ADR 0001). A place draws where Commerce put it. A block
goes where the seller puts it, in the page builder, and is a component of the CMS with settings of its own. So it is a list with a
contract, `MishkaCommerce.Plugin.Block`.

A plugin that is off must not break the pages its block is on. The block is written with a switch around it: it asks whether its plugin
is on and draws nothing otherwise. Taking the component away instead would leave an error on every page that has it, and lose what the
seller wrote in it.
