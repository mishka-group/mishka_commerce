# A segment is conditions, and tells nothing to someone who may not see buyers

The conditions of a segment compile to an Ash filter over `Customer` (`Buyers.Segments`), never to SQL text. A plugin's
field (`MishkaCommerce.Plugin.SegmentField`) gives an Ash expression too. A condition nobody understands any more, such as
one of a plugin that is off, matches nobody.

The number on the page is the filter, counted live. The rows of `SegmentMember` are kept by a job and exist so that joining
and leaving can be told; the first fill is quiet.

A seller with the discounts' right and without the customers' sees the name of a segment and no more: no count, no buyer.
A discount points at its segment without a foreign key. When the segment is gone the discount fits nobody, which is
safer than everybody, and its page says so.
