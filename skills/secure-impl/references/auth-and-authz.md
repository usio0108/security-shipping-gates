# Authentication and authorization

Authentication answers "who is this?". Authorization answers "what may they touch?". They are separate systems, and broken access control is the most commonly exploited class of web vulnerability — it sits at A01, the top of the OWASP Top 10, and the current edition explicitly folds in object-level and function-level API authorization failures. It is not an exotic attack; it is a user editing a number in a URL.

## Do not hand-roll authentication

Password hashing, session storage, token rotation, reset-link expiry, and email verification each have a correct answer and a dozen plausible wrong ones. Generated auth code typically implements about half of them. Use an established provider — OAuth with an existing identity provider, or a managed auth service. This is the highest-leverage decision available and it costs nothing at small scale.

## The failure mode to design against

A resource URL ends in an ID. The user decrements it and sees someone else's data. Same request shape, different verb, and they delete someone else's data instead.

Prevent it structurally rather than per-endpoint:
- Every read and write of user-owned data is scoped by the caller's ID, derived from the session on the server — never from a request parameter.
- Use unguessable IDs (UUID/ULID) as defense in depth. This is not authorization by itself; it only raises the cost of enumeration.
- Object-level checks belong as close to the data as possible. A check in one handler does not protect the other six handlers touching the same table.

## Row-level security: enabling it is not configuring it

When per-row database policies are available (for example, Postgres RLS on a managed backend), enabling the switch defaults to denying everything, which breaks the app. The tempting fix is a permissive "allow all authenticated users" policy to get things running again — that restores the app and removes the protection.

Rules:
- Policies must compare the row's owner column to the authenticated user's ID.
- `SELECT`, `INSERT`, `UPDATE`, `DELETE` are separate policies. Write each one deliberately. The dangerous case is usually one policy widened to everyone, not a missing policy.
- A green light in the dashboard means the switch is on. It says nothing about whether the policy expression is correct.
- Service-role / admin keys bypass all row policies by design. They belong only on the server, never in any bundle that reaches a browser.

## Verification (cheap and effective)

- **Two-account test.** Create accounts A and B. Logged in as B, try every way to reach A's resources — URL IDs, API calls, share links, exports. If anything opens, authorization is incomplete.
- **Logged-out test.** In a private window, hit the data endpoints directly with no session. Anything that returns data is a finding.

If either test opens someone else's data, the scoping is wrong — fix it and re-run both tests before calling the change done.

Both take minutes and require no code reading. Run them after any change to data access.
