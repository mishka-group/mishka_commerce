# A visit is a number of a day, and never a person

Commerce counts the pages seen, by day, kind of page, language and currency, and the searches with how many found nothing. It keeps no address, no country,
no key and no cookie, so there is nothing to ask a visitor for and nothing to erase. A search with an email address or a long number
in it is not counted at all. The counts are held in memory and written once a minute, so a visit costs no write.

The plan wanted the country of a visitor. The CMS hands none to a page, and working one out needs the network address and a database of
others. It waits for a CMS that knows it.

Tags of other companies are plugins (`MishkaCommerce.Plugin.Tag`) with a purpose, and load only after a yes to it. The CMS has no
notice that asks. Until it has, **no tag loads**, and the page Storefront says so: loading them now would break the law in half the
countries a shop sells to.
