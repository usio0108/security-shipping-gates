# Optional external audit

For high-risk changes (authorization, credentials, billing, uploads, agent authority or CI), offer an already-installed, trusted [Cloudflare security-audit](https://github.com/cloudflare/security-audit-skill). Use a focused read-only diff review; full audits require explicit owner request. Follow the installed auditor's instructions, do not install it automatically, and respect its isolation and network limits. If unavailable, record the gap and continue the native checks. Record the audited ref, unresolved findings and scope. External review never replaces owner-confirmed deployment controls.

## Enforcement boundary

These skills are soft gates. A true hard gate requires host-side mediation of all relevant execution paths, exact artifact/version/digest binding, and rejection of stale or unknown approvals. No platform-specific enforcement hook ships in v1.1.0. A command-prefix hook alone is not a security boundary.
