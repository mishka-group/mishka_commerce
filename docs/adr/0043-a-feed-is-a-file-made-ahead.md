# A product feed is a file made ahead, in parts

A feed of 100,000 products takes many seconds to make, and its address is open to everybody. So a request never makes one. A job builds
it when it is an hour old, ten minutes after a change, or when a person asks, reading a hundred products at a time as a guest. It is
kept in the database in parts, each version whole, and the old one is handed out until the new one is there. A feed that fails keeps
the file it had.

The database, and not the storage of the CMS, since a feed is no media of the seller: it would be in their library, counted in their
space, and open at a second address after it was switched off.
