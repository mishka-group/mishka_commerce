# A call is signed with its time, and its secret can be renewed

The signature covered the body alone, so whoever once saw a call could send it again a year later, and a secret that leaked could only be changed
by removing the webhook. The header is now `t=<second>,v1=<hmac of "t.body">`, the form other systems already write a check for, and a receiver
refuses what is older than five minutes. After a new secret a call has two `v1` for a day, so the other side changes it without losing one. No
version went out with the old header, so it is not sent beside this one.
