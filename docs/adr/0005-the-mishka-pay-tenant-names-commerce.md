# The mishka_pay tenant is `commerce:<site_id>:<key_set>`, and the inbox is one global table

mishka_pay hands a keys plugin only `(provider, tenant)`, the first plugin that answers wins, and its
webhook and `:changed` events reach every listener in the node. Another package on the same site may
also take payments through it. So our tenant term says who it belongs to: `commerce:<site_id>:test`
or `commerce:<site_id>:live`. Our keys plugin answers only that shape, our listeners ignore every
other tenant (with a telemetry event), and the webhook address carries the same term. The inbox and
the rejections are global Ash resources, as mishka_pay asks, and are the only Commerce rows with no
`site_id`.

## Consequences

A test and a live key set have separate webhook addresses, so test events can never touch live
orders. The plan's "every row belongs to one store" has these two system tables as its exception. Two
packages that share one provider account still need the tenant in the inbox identity, which is asked
of mishka_pay.
