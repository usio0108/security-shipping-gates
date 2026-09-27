# Metered features: quota, rate limits, and billing state

When an endpoint costs money per invocation, the threat is no longer only data disclosure. An attacker who cannot read anything can still spend the budget.

## Rate limiting must be server-side

Say "server-side" explicitly when implementing this; the default assumption tends to land in the frontend, which enforces nothing. Also state where the app is deployed, because the correct implementation differs:

- **Long-lived server process** — in-memory or Redis-backed counter is fine.
- **Serverless / edge** — instances are ephemeral, so an in-memory counter resets constantly. Use a shared store (Redis, KV, the database) or the platform's own rate-limit primitive.

Limit on several keys, not just one: authenticated user ID, IP, and the expensive operation itself. Return `429` with `Retry-After`. Cap concurrent in-flight jobs per user as well as the request rate — one user queuing a hundred long jobs is a different attack from one user sending a hundred fast requests.

## Billing state belongs where the user cannot write it

The classic loss: plan tier and remaining quota stored in a user-editable profile row. The database policies were otherwise correct, so no scanner flagged anything. The user edited their own row, set the plan to paid and the quota to unlimited, and ran up the bill.

Therefore:
- `plan_tier`, `credits_remaining`, `subscription_status`, `role` are read-only to the user. Only server-side code with elevated credentials writes them.
- Derive subscription state from the payment provider (webhook or API lookup), not from a client-submitted value.
- Look up price by product ID on the server. Never accept an amount from the request.
- Decrement quota in the same transaction as the work, or reserve it before the call and settle after — otherwise concurrent requests race past the limit.

This class of bug has no code defect to find. The code is correct; the direction of trust is inverted. Static scanners will not catch it.

## Free credits are an attack surface

Any giveaway — signup bonus, promo, referral — is a business-logic vulnerability from the attacker's point of view. A script registering a thousand accounts to claim it spends your money.

Two layers:
1. **Business-logic locks** — verified email before credits activate, lifetime cap per account, per-payment-method or per-device limits on referral rewards.
2. **Spend alerts and hard budget caps in every provider dashboard.** This is the only control that helps once the first layer is bypassed. Set it before launch, not after the incident.

## Abuse-shaped usage

Metered features get used in ways the pricing model did not anticipate: the same file submitted repeatedly, deliberately maximal input sizes, jobs cancelled and resubmitted to dodge the counter. Cap input size, deduplicate by content hash where it makes sense, and count usage at job start rather than job completion.
