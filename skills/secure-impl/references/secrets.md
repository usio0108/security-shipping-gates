# Keys, env vars, and what may reach the browser

## Public keys and secret keys are different things

Some keys are designed to be visible in client code. A publishable/anon key appearing in a frontend bundle is normal — its safety comes from server-side rules (row policies, domain restrictions), not from being hidden. Treating it as a leak causes needless panic; treating a real secret as public causes a bill.

Classify by name, then confirm in the provider's dashboard:
- Contains `publishable`, `public`, `anon`, `client` → intended for the browser.
- Contains `secret`, `private`, `service`, `admin`, `master` → server-only, never in client code, not for one commit, not temporarily.
- Unsure → check the provider's docs before using it. Do not guess.

## Framework-specific exposure rules

Build tools expose env vars to the client based on a prefix. These are the common ones:

| Framework | Prefix that ships to the browser |
|---|---|
| Next.js | `NEXT_PUBLIC_` |
| Vite | `VITE_` |
| Create React App | `REACT_APP_` |
| Nuxt | `public` block in runtime config |
| Expo | `EXPO_PUBLIC_` |

This is intended behavior, not a bug. Putting a real secret behind one of these prefixes publishes it. Anything genuinely secret must be read only in server-side code paths (route handlers, server actions, edge/serverless functions) and never imported into a component that renders on the client.

## Anything that entered git history is compromised

Deleting the file and committing again does not help — history is the point of git. Automated scanners watch public pushes continuously and read history, not just HEAD. A key exposed for seconds should be treated as exposed.

The only remediation is rotation at the provider:
1. Issue a new key.
2. Deploy it and confirm the service works.
3. Revoke the old one.

If there is evidence the key is already being used by someone else, revoke immediately and accept the downtime.

Purging history (`git filter-repo`, BFG) is optional cleanup afterward. It is not remediation, and it does not un-leak the key.

## Standing hygiene

- Keep `.env*` in `.gitignore` from the first commit, and commit a `.env.example` with empty values instead.
- Separate credentials per environment. Development must not hold production keys.
- Scope keys to the minimum permission and, where the provider allows, restrict by domain or IP.
- Enable secret scanning and push protection on the repository so a mistake is blocked rather than discovered later.
- Enable two-factor authentication on every account in the chain: source host, deploy platform, database, domain registrar, and each API provider. Clean code does not help if the account holding it is taken over.
