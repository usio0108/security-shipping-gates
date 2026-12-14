# security-shipping-gates

Security-focused `SKILL.md` skills for AI coding agents — vet, implement, and audit before shipping.

## Why "gates," not "security tips"

These three skills aren't grouped because they're all about security. They're grouped because each one sits at a specific point in the pipeline of shipping a feature — a gate the work passes through, not a topic it belongs to.

| Gate | Skill | Triggers when |
|---|---|---|
| 1. Before pulling in external code | [`dep-vetting`](skills/dep-vetting/) | About to install an npm/PyPI package, add an MCP server, or install someone else's skill |
| 2. While writing the feature | [`secure-impl`](skills/secure-impl/) | Implementing uploads, auth, per-user data, paid API calls, quotas, or LLM/agent features |
| 3. Before shipping | [`preflight-audit`](skills/preflight-audit/) | About to deploy, launch, or open signups |

If a new skill doesn't correspond to one of these gates — even if it's security-flavored (e.g. "explain OAuth flows") — it doesn't belong in this plugin.

## Skills

- **[dep-vetting](skills/dep-vetting/SKILL.md)** — verifies a package actually exists on the registry, checks its age, download volume, typosquat lookalikes, and install-time scripts; reviews MCP servers and third-party agent skills for credential-exfiltrating instructions before they're installed.
- **[secure-impl](skills/secure-impl/SKILL.md)** — five security-by-default rules applied while writing code, plus routed references for uploads, auth/authz, secrets, cost/quota, and AI/agent features.
- **[preflight-audit](skills/preflight-audit/SKILL.md)** — automated secret/exposure scan plus a manual test checklist (cross-account access, logged-out access, error leakage, spend caps, 2FA) to run before deploying.

## Optional audit engine

For a high-risk code change, offer a focused review with an already-installed and trusted [Cloudflare security-audit-skill](https://github.com/cloudflare/security-audit-skill). Full audits require an explicit request. See [audit integration](docs/audit-integration.md).

These are **soft gates** enforced by agent instructions, not a sandbox or mandatory CI policy. Script success is evidence, not installation approval or proof of security.

## Install

See [docs/installing.md](docs/installing.md).

Install for Claude Code, Cursor, Codex, Gemini CLI, and many other agents via the [`skills` CLI](https://www.npmjs.com/package/skills):

```
npx skills add usio0108/security-shipping-gates       # this project only
npx skills add usio0108/security-shipping-gates -g    # all projects
```

Or, for Claude Code specifically, via the plugin marketplace:

```
/plugin marketplace add usio0108/security-shipping-gates
/plugin install shipping-gates@security-shipping-gates
```

## Version and tests

Current version: **1.1.0**. See [CHANGELOG.md](CHANGELOG.md). Run offline regression checks with `bash tests/regression.sh`.

## License

[MIT](LICENSE)
