#!/usr/bin/env bash
# Pre-launch secret & exposure scan.
# Reports CANDIDATES for human triage. Not a verdict, and not a substitute
# for the manual tests in SKILL.md.
#
# Usage: bash scan_repo.sh [project-path]

set -uo pipefail
ROOT="${1:-.}"
cd "$ROOT" || { echo "cannot cd to $ROOT"; exit 1; }

EXCLUDES=(--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist
          --exclude-dir=build --exclude-dir=.next --exclude-dir=vendor
          --exclude-dir=.venv --exclude-dir=venv --exclude-dir=coverage
          --exclude-dir=.output --exclude-dir=target)

# Each `head -N` below caps how many matches print per section, not how many are
# found — this script scans everything, it just avoids flooding the report.
# Sections 1-3 (admin/service keys, public-prefix secrets, provider key patterns)
# use 40: these patterns are broad and a large hit count is itself informative,
# so a bit more room is kept before truncating. Section 5 (hardcoded credential
# assignments) uses 30 for the same reason, scaled down since it's already
# filtered by file extension. The rest (4, 6, 7, 9, 10) use 20: private-key
# blocks, tracked .env files, .env history, permissive RLS policies, and debug
# routes are each rare and specific enough that 20 is already generous.
# Deliberately kept as separate per-section values rather than one shared
# constant: the caps differ intentionally by how broad/noisy each pattern is,
# and collapsing them would either truncate the broad sections too aggressively
# or let the narrow ones print more than they ever will in practice.
hits=0
section() { printf '\n=== %s ===\n' "$1"; }
report()  { if [ -n "$1" ]; then printf '%s\n' "$1"; hits=$((hits+1)); else echo "none found"; fi; }

redact_matches() { sed -nE 's/^([^:]+:[0-9]+):.*/\1:[REDACTED candidate]/p'; }

echo "Scanning: $(pwd)"

section "1. Admin / service-role keys anywhere in source"
report "$(grep -rniE 'service[_-]?role|SUPABASE_SERVICE|admin[_-]?key|master[_-]?key' \
        "${EXCLUDES[@]}" . 2>/dev/null | head -40 | redact_matches)"

section "2. Secret-looking values behind public env prefixes"
# These prefixes ship to the browser by design; a secret behind one is published.
report "$(grep -rniE '(NEXT_PUBLIC|VITE|REACT_APP|EXPO_PUBLIC|PUBLIC)_[A-Z0-9_]*(SECRET|PRIVATE|SERVICE|TOKEN|PASSWORD|API_KEY)' \
        "${EXCLUDES[@]}" . 2>/dev/null | head -40 | redact_matches)"

section "3. Provider key patterns in tracked files"
report "$(grep -rnE '(sk-[A-Za-z0-9_-]{16,}|sk_live_[A-Za-z0-9]{10,}|rk_live_[A-Za-z0-9]{10,}|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{30,})' \
        "${EXCLUDES[@]}" . 2>/dev/null | head -40 | redact_matches)"

section "4. Private key blocks"
report "$(grep -rn 'BEGIN [A-Z ]*PRIVATE KEY' "${EXCLUDES[@]}" . 2>/dev/null | head -20 | redact_matches)"

section "5. Hardcoded credentials in assignments"
report "$(grep -rniE '(password|passwd|secret|api_?key|auth_?token)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{8,}["'"'"']' \
        "${EXCLUDES[@]}" --include='*.js' --include='*.ts' --include='*.jsx' --include='*.tsx' \
        --include='*.py' --include='*.go' --include='*.rb' --include='*.php' . 2>/dev/null \
        | grep -viE 'process\.env|import\.meta\.env|os\.environ|getenv|example|placeholder|your[_-]?key|xxx' | head -30 | redact_matches)"

section "6. .env files tracked by git (currently)"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  report "$(git ls-files 2>/dev/null | grep -E '(^|/)\.env' | head -20)"
else
  echo "not a git repository — skipped"
fi

section "7. .env files anywhere in git history"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  hist="$(git log --all --pretty=format: --name-only --diff-filter=A 2>/dev/null \
          | grep -E '(^|/)\.env' | sort -u | head -20)"
  if [ -n "$hist" ]; then
    echo "$hist"
    echo ">> Any key ever committed must be ROTATED at the provider. Deleting the file does not help."
    hits=$((hits+1))
  else
    echo "none found"
  fi
else
  echo "not a git repository — skipped"
fi

section "8. .gitignore coverage"
if [ -f .gitignore ]; then
  grep -qE '(^|/)\.env' .gitignore && echo ".env pattern present: OK" || { echo "MISSING: .env is not ignored"; hits=$((hits+1)); }
else
  echo "MISSING: no .gitignore at project root"; hits=$((hits+1))
fi

section "9. Permissive row-level-security policies"
report "$(grep -rniE 'using[[:space:]]*\([[:space:]]*true[[:space:]]*\)|to[[:space:]]+(public|anon)[[:space:]]+using' \
        "${EXCLUDES[@]}" --include='*.sql' . 2>/dev/null | head -20 | redact_matches)"

section "10. Debug / test routes that may still be live"
report "$(find . -path ./node_modules -prune -o -type d \( -name 'debug' -o -name 'test-*' -o -name '_debug' -o -name 'admin-test' \) -print 2>/dev/null | head -20)"

printf '\n=== SUMMARY ===\n'
echo "Sections with candidates: $hits"
cat <<'EOF'

Reminder for triage:
  - publishable / anon / public / client keys in frontend code are EXPECTED, not leaks
  - secret / private / service / admin keys in client-reachable code are CONFIRMED exposures
  - any actual secret ever committed to git must be rotated at the provider, not just deleted
  - a clean scan does NOT mean the app is secure; broken access control and business-logic
    flaws are invisible here. Run the manual tests in SKILL.md.
EOF
