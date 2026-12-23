# Trying your shop with test keys

You can buy in your own shop, from the cart to the thank you page, without spending anything. This is how, with Stripe. It
takes about ten minutes.

## What a key is

A provider such as Stripe knows your shop by a few long texts, called keys. There are two sets of them:

- **Test keys** begin with `pk_test_` and `sk_test_`. No real money ever moves with them.
- **Live keys** begin with `pk_live_` and `sk_live_`. Buyers pay real money.

Commerce keeps the two sets apart. If you paste a live key into a box for test keys, it says so and does not save it.

**A secret key is like the key of your till.** Paste it only into the box in Commerce. Never send it in an email or a chat,
to anyone, us included. Once it is saved nobody can read it again, not even you: the page only says "Saved".

## 1. Copy the test keys

1. Sign in to your Stripe account and turn on its test mode.
2. Open Developers, then API keys.
3. Leave that page open. You need the publishable key and the secret key.

## 2. Connect Stripe

1. In the admin open Commerce, then **Payments**.
2. Press **Connect a provider** and pick Stripe.
3. Leave **Test mode** picked.
4. Paste the two keys, each in its box, and press **Connect**.

The page of Stripe opens. Its state is "Test mode", and it says what is still missing.

## 3. Let Stripe tell the shop about a payment

1. On that page, under "What the provider tells the store", copy the **Address**.
2. At Stripe, still in test mode, open Developers, then Webhooks, and add an endpoint with that address. Tick every event
   about checkouts, payments, refunds and disputes.
3. Stripe shows a **signing secret**, which begins with `whsec_`. Copy it.
4. Back in Commerce press **Paste new keys** and paste it into the box for the webhook secret. Leave the other boxes empty:
   an empty box keeps what is saved.

## 4. See that it works

Press **Check the connection**. Each line gets a tick, or says in one sentence what to do.

Then buy something in your shop. Stripe's own test card is `4242 4242 4242 4242`, with any date in the future and any three
digits. The card `4000 0000 0000 0002` is always declined, so you can see what a buyer sees then.

## 5. Take real money

1. Turn off Stripe's test mode, copy the live keys, and add the webhook once more: Stripe keeps the two apart.
2. Press **Paste new keys** and paste them into the boxes for live keys.
3. Switch from Test mode to **Live**. Commerce asks first.
4. If you collect tax, open **Tax** and add your places again: the ones of test mode do not count for real orders.

What was bought in test mode stays a test. It is in no figure of your shop.

## If something is wrong

| You see | Do this |
|---|---|
| "The saved keys can no longer be read" | Paste them once more |
| "This is a live key. Put it with the live keys." | Copy the key that begins with `sk_test_` |
| A message was "Not believed" | The signing secret is of another address or of the other mode. Copy it again |
| A payment stands in "Needs you" | Money came and no order was made. **Accept** makes the order, **Give back** returns the money, and needs the permission "Give money back to a buyer" too |
| It says "Giving back…" for long | The provider has not answered yet and is asked again by itself. The money goes back once, however often **Try again** is pressed |
