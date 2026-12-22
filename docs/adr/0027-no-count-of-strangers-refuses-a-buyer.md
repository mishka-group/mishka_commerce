# No count that strangers can fill refuses a buyer's code

Wrong codes are limited where one person or one network is: 10 in ten minutes for a visitor, 10 for a signed-in account,
100 for a network (IPv4 /24, IPv6 /64). A limit for the whole store was built and taken out: one guesser filled it
and every guest was refused. The store's count stays and only watches. As it reaches 200 it tells the sellers once in the
window, on Overview and on Discounts, and refuses nobody.

The network is the client address the CMS worked out (`client_request.remote_ip`, by its `trusted_proxies`), never a header
we read. Without an address there is no network limit.

What keeps a code is the code. Every made one comes from `Offers.Codes.word/0`: ten characters of 31 from the system's
strong random source, 31^10 = 819,628,286,980,801 or 49.5 bits. With 5,000 of them in a store a try is right once in
1.6 × 10^11, so a million tries a day find one after about 450 years. A typed code such as SUMMER10 is public, and the form
says so.
