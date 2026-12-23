# What a product looks like is worked out in one place, and is never a name

A product or a variant is drawn in many places: rows, cards, a batch, the shop, an order. One shape says how, `Catalogue.Look`, loaded as
`look` and drawn by `Components.swatch/1`. It is, in this order: the photo of the variant, the main photo of the product, the picture of its
option value, and else a tile, a colour with an icon. The colour is the option value's, else the product's, else one of the palette.

**A colour is six digits a seller chose, never read out of a name.** A list of colour names would work in one language and guess in it: Moss
is green for one shop and a scent for another. So `OptionType.looks` keeps, by its value, a colour and a picture. The values stay plain texts,
since variants, orders and the API name them so.

**What nobody chose is not grey.** The palette gives a colour by the product's id, the same each time, and the kind gives the icon. Both are
open to a plugin (`Plugin.Palette`, `icon:` of `Plugin.ProductKind`). Icons are Commerce's drawn ones and the core's library.

**The ink is worked out**, dark or white, whichever is readable, so no colour is refused for its contrast. The name always stands beside.

**A photo of one variant is not another's.** A variant takes the first photo that shows no one variant, so Ink is not drawn with Moss's mug.

**An order line keeps the look it was sold with**, as it keeps its name. One that is placed without gets the look of that moment.

A photo is still needed to go live. A picture thrown out of the library takes the photo with it, and such a product stays live as its tile. It
used to refuse every later save, of a price too; now only a save that takes the last photo off itself is refused.

**A zone, a box and the store have a tile of the same shape** (`Fragments.OwnTile`, `Calculations.OwnLook`): a colour and an icon the seller
may choose, else the palette and the usual icon. A store is drawn by its site's logo until somebody chose one of the two.
