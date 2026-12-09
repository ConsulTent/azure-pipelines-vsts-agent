#!/usr/bin/env bash
# Offline self-check for vuln-gate.sh: stubs docker and curl with a small SARIF fixture.
#   bash .github/vuln-gate.test.sh
set -euo pipefail
gate=$(cd "$(dirname "$0")" && pwd)/vuln-gate.sh
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir "$t/bin"

# rules: 0 az pyjwt critical, 1 pip-vendored certifi critical (DHI path), 2 deb KEV (CISA feed only),
# 3 golang KEV (Scout only), 4 hostile pypi name, 5 medium (ignored), 6 critical pypi outside az's Python
cat >"$t/fixed.sarif" <<'EOF'
{"runs":[{"tool":{"driver":{"rules":[
 {"id":"CVE-2026-0001","properties":{"cvssV3_severity":"CRITICAL","fixed_version":"2.14.0","purls":["pkg:pypi/pyjwt@2.13.0"]}},
 {"id":"CVE-2026-0002","properties":{"cvssV3_severity":"CRITICAL","fixed_version":"2026.10.18","purls":["pkg:pypi/certifi@2024.7.4"]}},
 {"id":"CVE-2026-0003","properties":{"cvssV3_severity":"HIGH","fixed_version":"1.0.9-2ubuntu0.1","purls":["pkg:deb/ubuntu/brotli@1.0.9-2build6?os_distro=jammy"]}},
 {"id":"CVE-2026-0004","properties":{"cvssV3_severity":"HIGH","fixed_version":"1.27.2","purls":["pkg:golang/stdlib@1.27.1"]}},
 {"id":"CVE-2026-0005","properties":{"cvssV3_severity":"CRITICAL","fixed_version":"1.1;id","purls":["pkg:pypi/-evil@1.0"]}},
 {"id":"CVE-2026-0006","properties":{"cvssV3_severity":"MEDIUM","fixed_version":"2.8.0","purls":["pkg:pypi/urllib3@2.7.0"]}},
 {"id":"CVE-2026-0007","properties":{"cvssV3_severity":"CRITICAL","fixed_version":"2.33.0","purls":["pkg:pypi/requests@2.0"]}}]}},
 "results":[
 {"ruleIndex":0,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/opt/az/lib/python3.14/site-packages/jwt/api_jwt.py"}}}]},
 {"ruleIndex":1,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/opt/azure-cli/lib/python3.14/site-packages/pip/_vendor/bom.cdx.json"}}}]},
 {"ruleIndex":2,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/var/lib/dpkg/status"}}}]},
 {"ruleIndex":3,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/usr/bin/tool"}}}]},
 {"ruleIndex":4,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/opt/az/lib/python3.14/site-packages/evil/x.py"}}}]},
 {"ruleIndex":5,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/opt/az/lib/python3.14/site-packages/urllib3/x.py"}}}]},
 {"ruleIndex":6,"locations":[{"physicalLocation":{"artifactLocation":{"uri":"/usr/lib/python3/dist-packages/requests/x.py"}}}]}]}]}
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
echo '{"vulnerabilities":[{"cveID":"CVE-2026-0003"},{"cveID":"$(id)"}]}'
EOF
chmod +x "$t/bin/docker" "$t/bin/curl"

run() { : >"$t/out"; PATH="$t/bin:$PATH" GITHUB_OUTPUT="$t/out" GITHUB_STEP_SUMMARY=/dev/null bash "$gate" registry://x:y "$@" >"$t/log"; }
get() { sed -n "s/^$1=//p" "$t/out"; }
check() { [ "$2" = "$3" ] || { echo "FAIL $1: got '$2', want '$3'"; exit 1; }; }

run
check py_fixes "$(get py_fixes)" "certifi>=2026.10.18 pip pyjwt>=2.14.0"
check kev_rebuildable "$(get kev_rebuildable)" "CVE-2026-0003"
check rejected "$(grep -c '::warning::not auto-patching.*-evil' "$t/log")" 1
if run --gate; then check gate-exit 0 1; fi

if CURL_FAIL=1 run --gate; then check gate-exit-without-cisa 0 1; fi # Scout's own KEV flag still gates
check kev_rebuildable-without-cisa "$(get kev_rebuildable)" ""
check feed-warning "$(grep -c '::warning::CISA KEV feed unavailable' "$t/log")" 1
echo "vuln-gate.sh: all checks passed"
