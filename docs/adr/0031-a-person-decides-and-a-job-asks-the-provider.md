# A person decides, and a job asks the provider

"Give back" and "Collect tax there" write what was decided and return. A job asks the provider, and the row says how it
went to everybody who looks. Before, the press itself asked: the page stood still for as long as the provider took, a
reload lost the answer, and a tab closed at the wrong moment left money or a tax place that nobody knew the state of.

**A give-back** is the payment's `given_back_at`, never taken back, so no order can take that money while anybody is unsure
where it is. The job `:drive` sends it (`Pay.SendingBack`). It stays one refund, because the payment is read at the provider
before each send, its reference is always the id of the payment, and it is written on the payment before it is sent. What is
in its way is `give_back_trouble`: one that passes is tried again by the job, any other waits for "Try again".

**A tax place** is `:starting`, `:collecting`, `:stopping` or stopped. Its job (`Pay.TaxPlacing`) lists the places at the
tax service before it registers or ends one, and takes over the one it finds. So a lost answer makes no second registration,
and nothing the provider may be taxing is off the page. The provider has no reference of ours to look for, so after an ask
whose answer was lost the job waits two minutes before "nothing is there" is believed.

**A no is believed only when it is certain.** mishka_pay answers `Invalid` for a refund sent again after its answer was
lost (mishka_pay #84), though the provider made it. So a refund is called refused only after the payment and its refunds
were read again.

Giving back asks for the permission of refunds beside that of payments, in the resource: the ready set `bookkeeper` sees the
money that waits and cannot move it.

## Refused

- `start_async` in the page. The answer still dies with the tab, and two tabs ask twice.
- Take `given_back_at` away when the provider says no. An order could then take money that is on its way back.
