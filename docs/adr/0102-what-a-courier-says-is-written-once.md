# What a courier says is written once, and the furthest wins

A courier tells of a parcel late, twice, and in another order than it happened. Its plugin hands us scans (`Plugin.Carrier.Scan`), from a webhook it proved or as a job
asks it, through one door (`Delivery.Tracking`).

- A scan has a key, the courier's own or one made of its kind, moment and place. It is a row that is unique for the parcel, and the row is
  what is written once: the parcel moves, the emails go and the plugins hear only for a scan that was new.
- The parcel goes to the furthest place its scans name and never back by one that came late. "Delivered" ends it. "Came back" and "lost" win over "on its way", and a
  parcel somebody took for lost goes on when it is scanned again.
- A person's word and a courier's are rows of the same list, each with who said it.
- `label/1` is given the id of the parcel as its reference, the same at each try. An answer that never came is asked for again and buys no second label.

A parcel is slow when nothing was heard of it for the days the store set (`quiet_days`). Of a number a person typed nobody hears anything, so another setting counts for those
(`unseen_days`). A mark is written once (`quiet_from`), told once, and gone with the next scan. We do not guess a date of arrival: `expected_at` is the courier's or it is empty.

Commerce ships no real courier. The contract, `CarrierCase` and the example of `usage-rules/kinds.md` are what one is written from.
