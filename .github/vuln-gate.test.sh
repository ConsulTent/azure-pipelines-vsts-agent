#!/usr/bin/env bash
# Offline self-check for vuln-gate.sh: stubs docker and curl with a small SARIF fixture.
#   bash .github/vuln-gate.test.sh
set -euo pipefail
gate=$(cd "$(dirname "$0")" && pwd)/vuln-gate.sh
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir "$t/bin"

# rules: 0 critical pypi (KEV via CISA, still not rebuildable: az upgrades itself at container start),
# 1 deb KEV (CISA feed only), 2 golang KEV (Scout only), 3 medium (ignored)
cat >"$t/fixed.sarif" <<'EOF'
{"runs":[{"tool":{"driver":{"rules":[
 {"id":"CVE-2026-0001","properties":{"cvssV3_severity":"CRITICAL","fixed_version":"2.14.0","purls":["pkg:pypi/pyjwt@2.13.0"]}},
 {"id":"CVE-2026-0003","properties":{"cvssV3_severity":"HIGH","fixed_version":"1.0.9-2ubuntu0.1","purls":["pkg:deb/ubuntu/brotli@1.0.9-2build6?os_distro=jammy"]}},
 {"id":"CVE-2026-0004","properties":{"cvssV3_severity":"HIGH","fixed_version":"1.27.2","purls":["pkg:golang/stdlib@1.27.1"]}},
 {"id":"CVE-2026-0006","properties":{"cvssV3_severity":"MEDIUM","fixed_version":"2.8.0","purls":["pkg:pypi/urllib3@2.7.0"]}}]}}}]}
EOF
cat >"$t/bin/docker" <<EOF
#!/usr/bin/env bash
case "\$*" in
  "scout version") ;;
  *--only-fixed*) cat "$t/fixed.sarif" ;;
  *--only-cisa-kev*) echo '{"runs":[{"tool":{"driver":{"rules":[{"id":"CVE-2026-0004"}]}}}]}' ;;
esac
EOF
cat >"$t/bin/curl" <<'EOF'
#!/usr/bin/env bash
[ -z "${CURL_FAIL:-}" ] || exit 22
echo '{"vulnerabilities":[{"cveID":"CVE-2026-0001"},{"cveID":"CVE-2026-0003"},{"cveID":"$(id)"}]}'
EOF
chmod +x "$t/bin/docker" "$t/bin/curl"

run() { : >"$t/out"; PATH="$t/bin:$PATH" GITHUB_OUTPUT="$t/out" GITHUB_STEP_SUMMARY=/dev/null bash "$gate" registry://x:y "$@" >"$t/log"; }
get() { sed -n "s/^$1=//p" "$t/out"; }
check() { [ "$2" = "$3" ] || { echo "FAIL $1: got '$2', want '$3'"; exit 1; }; }

run
check kev_rebuildable "$(get kev_rebuildable)" "CVE-2026-0003"
if run --gate; then check gate-exit 0 1; fi

if CURL_FAIL=1 run --gate; then check gate-exit-without-cisa 0 1; fi # Scout's own KEV flag still gates
check kev_rebuildable-without-cisa "$(get kev_rebuildable)" ""
check feed-warning "$(grep -c '::warning::CISA KEV feed unavailable' "$t/log")" 1
echo "vuln-gate.sh: all checks passed"
