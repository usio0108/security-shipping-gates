#!/usr/bin/env bash
# Public registry metadata only. Never install or execute packages.
set -uo pipefail
PKG="${1:-}"; ECO="${2:-npm}"; VERSION="${3:-}"

die() { printf '%s\n' "$1" >&2; exit 4; }
[ "$#" -le 3 ] && [ -n "$PKG" ] || die 'usage: check_package.sh <package-name> [npm|pypi] [exact-version]'
command -v curl >/dev/null || die 'curl missing; unverified'
case "$ECO" in
 npm)
  [[ "$PKG" =~ ^(@[a-zA-Z0-9][a-zA-Z0-9._-]*/)?[a-zA-Z0-9][a-zA-Z0-9._-]*$ ]] || die 'invalid npm name'
  command -v node >/dev/null || die 'node missing; unverified'
  URL="https://registry.npmjs.org/$(printf '%s' "$PKG" | sed 's|/|%2F|g')" ;;
 pypi)
  [[ "$PKG" =~ ^[a-zA-Z0-9]([a-zA-Z0-9._-]*[a-zA-Z0-9])?$ ]] || die 'invalid PyPI name'
  command -v python3 >/dev/null || die 'python3 missing; unverified'
  URL="https://pypi.org/pypi/$PKG/json" ;;
 *) die 'unsupported ecosystem' ;;
esac
if [ -n "$VERSION" ]; then
 [[ "$VERSION" =~ ^[0-9][a-zA-Z0-9.+_!-]*$ ]] || die 'supply an exact version, not a range or tag'
fi
TMPD="$(mktemp -d)" || die 'cannot create temp directory'
trap 'rm -rf "$TMPD"' EXIT
HTTP="$(curl -sS --max-time 40 --output "$TMPD/meta.json" --write-out '%{http_code}' "$URL")" || die 'registry network failure; unverified'
case "$HTTP" in
 200) ;;
 404) echo 'NOT FOUND on registry; do not install'; exit 2 ;;
 *) die "registry HTTP $HTTP; unverified" ;;
esac
if [ "$ECO" = npm ]; then
 node - "$TMPD/meta.json" "$VERSION" <<'NODE'
const fs = require("fs");
try {
 const m = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
 if (!m.name || !m.versions || !m["dist-tags"]?.latest) throw Error();
 const version = process.argv[3] || m["dist-tags"].latest;
 if (!Object.prototype.hasOwnProperty.call(m.versions, version)) { console.log("Exact version not found"); process.exit(2); }
 const v = m.versions[version];
 const age = (Date.now() - Date.parse(m.time?.created)) / 86400000;
 const repo = typeof v.repository === "string" ? v.repository : v.repository?.url;
 const scripts = Object.keys(v.scripts || {}).filter(s => /^(preinstall|install|postinstall|prepare|prepublish)$/.test(s));
 const count = Array.isArray(m.maintainers) ? m.maintainers.length : null;
 const warn = [];
 if (!Number.isFinite(age) || age < 180) warn.push("young or unknown package age");
 if (Object.keys(m.versions).length <= 2) warn.push("few releases");
 if (!repo || !v.license || count === null || count <= 1) warn.push("limited or unverified provenance");
 if (scripts.length) warn.push("install-time scripts present");
 if (v.deprecated) warn.push("deprecated release");
 const rows = {"checked version":version,"latest version":m["dist-tags"].latest,"created":m.time?.created,"version published":m.time?.[version],"version count":Object.keys(m.versions).length,"repository (unverified)":repo,"license":v.license,"maintainers":count,"install-time scripts":scripts.join(", ")||"none declared","integrity":v.dist?.integrity};
 for (const [k,val] of Object.entries(rows)) console.log(k+": "+String(val??"unknown").replace(/[\x00-\x1f\x7f]/g," ").slice(0,200));
 for (const w of warn) console.log("WARNING: "+w);
 process.exit(warn.length?3:0);
} catch { console.error("Invalid npm metadata; unverified"); process.exit(4); }
NODE
 RC=$?
 case "$RC" in 0|3) ;; 2) exit 2 ;; *) exit 4 ;; esac
 DL_HTTP="$(curl -sS --max-time 15 --output "$TMPD/download.json" --write-out '%{http_code}' "https://api.npmjs.org/downloads/point/last-week/$PKG" 2>/dev/null)" || DL_HTTP=unavailable
 if [ "$DL_HTTP" = 200 ]; then
  node - "$TMPD/download.json" <<'NODE'
try {
 const n=JSON.parse(require("fs").readFileSync(process.argv[2],"utf8")).downloads;
 if(!Number.isSafeInteger(n)||n<0)throw Error();
 console.log("last week downloads: "+n);
} catch { console.log("download volume unverified"); process.exit(3); }
NODE
  [ "$?" = 0 ] || RC=3
 else
  echo 'download volume unverified'; RC=3
 fi
else
 python3 - "$TMPD/meta.json" "$VERSION" <<'PY'
import datetime, json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        d=json.load(f)
    i, rel=d["info"],d["releases"]
    version=sys.argv[2] or i["version"]
    if not rel.get(version):
        print("Exact version not found or no release files")
        sys.exit(2)
    times=[datetime.datetime.fromisoformat(f["upload_time_iso_8601"].replace("Z","+00:00")) for files in rel.values() for f in files if f.get("upload_time_iso_8601")]
    age=(datetime.datetime.now(datetime.timezone.utc)-min(times)).days if times else None
    urls=i.get("project_urls") or {}
    source=urls.get("Source") or urls.get("Repository") or i.get("home_page")
    warnings=[]
    if age is None or age<180: warnings.append("young or unknown package age")
    if len(rel)<=2 or not source: warnings.append("limited provenance")
    if all(f.get("yanked") for f in rel[version]): warnings.append("yanked release")
    if any(f.get("packagetype")=="sdist" for f in rel[version]): warnings.append("source distribution; review build hooks")
    for k,v in {"checked version":version,"latest version":i["version"],"release count":len(rel),"age days":age,"project source (current metadata)":source,"release file count":len(rel[version])}.items():
        print(k+": "+"".join(c if c.isprintable() else " " for c in str(v))[:200])
    for w in warnings: print("WARNING: "+w)
    print("PyPI download volume and build code not verified.")
    sys.exit(3 if warnings else 0)
except Exception:
    print("Invalid PyPI metadata; unverified",file=sys.stderr)
    sys.exit(4)
PY
 RC=$?
 case "$RC" in 0|3) ;; 2) exit 2 ;; *) exit 4 ;; esac
fi
echo 'Metadata is not approval. Verify publisher, look-alike names, exact artifact, hooks and dependencies before installation.'
exit "$RC"
