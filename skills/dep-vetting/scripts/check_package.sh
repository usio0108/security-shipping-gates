#!/usr/bin/env bash
# Check a package's registry record BEFORE installing it.
# Usage: bash check_package.sh <package-name> [npm|pypi]
#
# npm parsing uses node (present wherever npm is); pypi parsing uses python3.

set -uo pipefail
PKG="${1:-}"
ECO="${2:-npm}"

[ -z "$PKG" ] && { echo "usage: bash check_package.sh <package-name> [npm|pypi]"; exit 1; }
command -v curl >/dev/null || { echo "curl not available"; exit 1; }

echo "=== Checking '$PKG' on $ECO ==="

if [ "$ECO" = "npm" ]; then
  ENC="$(printf '%s' "$PKG" | sed 's|/|%2F|g')"
  TMPD="$(mktemp -d)"
  trap 'rm -rf "$TMPD"' EXIT
  # Full document (not the abbreviated one) — only it carries .time.created,
  # and package age is the strongest squat signal available.
  # 40s: full npm metadata docs can be large for packages with many versions;
  # generous enough to avoid false "unreachable" reads on a slow connection.
  curl -sS --max-time 40 "https://registry.npmjs.org/$ENC" -o "$TMPD/meta.json"
  if [ ! -s "$TMPD/meta.json" ] || grep -q '"Not found"\|"error"' "$TMPD/meta.json"; then
    echo "RESULT: NOT FOUND on the npm registry."
    echo ">> A suggested name that does not exist is very likely hallucinated."
    echo ">> Do NOT install, and do NOT publish anything under this name. Find the real package."
    exit 2
  fi

  if command -v node >/dev/null; then
    NPM_META_DIR="$TMPD" node -e '
      const fs = require("fs"), d = process.env.NPM_META_DIR;
      const m = JSON.parse(fs.readFileSync(d + "/meta.json", "utf8"));
      const versions = Object.keys(m.versions || {});
      const latest = (m["dist-tags"] || {}).latest || "unknown";
      const l = (m.versions || {})[latest] || {};
      const created = (m.time || {}).created || "unknown";
      const modified = (m.time || {}).modified || "unknown";
      const repo = (l.repository && (l.repository.url || l.repository)) || "NONE DECLARED";
      const allScripts = Object.keys(l.scripts || {});
      // Only these run automatically on `npm install`; lint/test/build do not.
      const scripts = allScripts.filter(function (s) {
        return /^(preinstall|install|postinstall|prepare|prepublish)$/.test(s);
      });
      const rows = [
        ["created", created],
        ["last publish", modified],
        ["latest version", latest],
        ["version count", versions.length],
        ["repository", repo],
        ["license", l.license || "NONE DECLARED"],
        ["maintainers", (l.maintainers || []).length],
        ["description", String(l.description || "NONE").slice(0, 90)],
        ["install-time scripts", scripts.length ? scripts.join(", ") : "none"],
      ];
      for (const [k, v] of rows) console.log(k.padEnd(17) + ": " + v);
      const ageDays = created !== "unknown"
        ? Math.floor((Date.now() - new Date(created)) / 86400000) : null;
      console.log("");
      // 180 days (~6 months): long enough that a genuinely useful package has
      // had time to accumulate real downloads and community trust, short
      // enough to still catch a squat registered ahead of an expected release.
      if (ageDays !== null && ageDays < 180) console.log(">> WARNING: package is only " + ageDays + " days old.");
      if (versions.length <= 2) console.log(">> WARNING: very few published versions.");
      if (repo === "NONE DECLARED") console.log(">> WARNING: no source repository declared - provenance unverifiable.");
      if (scripts.length)
        console.log(">> WARNING: runs code at INSTALL time, before you ever import it.");
    '
  else
    echo "(node not available - raw excerpt of latest version metadata)"
    head -c 600 "$TMPD/meta.json"; echo
  fi

  echo
  echo "--- download volume (may be blocked by network policy) ---"
  # 15s: small JSON endpoint, and this call is best-effort (network policy may
  # block it) — fail fast rather than stall the whole check on it.
  DL="$(curl -sS --max-time 15 "https://api.npmjs.org/downloads/point/last-week/$PKG" 2>/dev/null)"
  if printf '%s' "$DL" | grep -q '"downloads"'; then
    printf '%s\n' "$DL" | sed 's/.*"downloads":\([0-9]*\).*/last week downloads: \1/'
  else
    echo "unavailable here - open https://www.npmjs.com/package/$PKG and check manually"
  fi

elif [ "$ECO" = "pypi" ]; then
  # 25s: PyPI's project JSON lists every release and file, so it's larger than
  # the download-count call above but smaller than npm's full metadata doc.
  BODY="$(curl -sS --max-time 25 "https://pypi.org/pypi/$PKG/json")"
  case "$BODY" in
    ''|*'"message": "Not Found"'*)
      echo "RESULT: NOT FOUND on PyPI. Very likely a hallucinated name. Do not install."
      exit 2 ;;
  esac
  if command -v python3 >/dev/null; then
    printf '%s' "$BODY" | python3 -c '
import json, sys
d = json.load(sys.stdin)
i = d.get("info", {})
rel = d.get("releases", {})
urls = d.get("urls", [])
rows = [
    ("latest version", i.get("version", "unknown")),
    ("release count",  len(rel)),
    ("summary",        (i.get("summary") or "NONE")[:90]),
    ("home page",      i.get("home_page") or i.get("project_url") or "NONE DECLARED"),
    ("license",        i.get("license") or "NONE DECLARED"),
    ("author",         i.get("author") or "unknown"),
    ("latest upload",  urls[0].get("upload_time", "unknown") if urls else "unknown"),
]
for k, v in rows:
    print("{:<17}: {}".format(k, v))
print()
if len(rel) <= 2:
    print(">> WARNING: very few releases.")
if not (i.get("home_page") or i.get("project_url")):
    print(">> WARNING: no project URL - provenance unverifiable.")
'
  else
    printf '%s' "$BODY" | head -c 600; echo
  fi
else
  echo "unknown ecosystem: $ECO (use npm or pypi)"; exit 1
fi

cat <<'EOF'

--- triage ---
STOP and ask the user if any of these hold:
  * package does not exist                  -> the name was invented; find the real one
  * created recently but claims maturity    -> possible squat
  * download volume implausibly low         -> possible squat
  * no repository, no license, lone author  -> unverifiable provenance
  * name is one character/hyphen away from a popular package -> typosquat
  * runs preinstall/postinstall with no native build step    -> executes on install

Install scripts run BEFORE the package is ever imported. Verify first, install second.
EOF
