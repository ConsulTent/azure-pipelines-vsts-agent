#!/usr/bin/env bash
# Scans an image with Docker Scout and reports fixable critical and CISA KEV CVEs.
#   bash .github/vuln-gate.sh <local://image:tag | registry://repo:tag> [--gate]
# Scan registry refs or fresh builds only: a stale local image gives stale results.
# Writes to $GITHUB_OUTPUT, one line each:
#   py_fixes         pip specs for critical/KEV fixes in az's bundled Python (the Dockerfiles' AZ_PY_FIXES)
#   kev_rebuildable  KEV CVEs whose fix a rebuild can apply (deb/apk upgrade, or AZ_PY_FIXES)
# --gate: exit 1 when a KEV CVE with a released fix remains.
# Never compares versions: Debian and Ubuntu backport fixes into the same upstream version,
# so "fixed" comes from Scout's distro-aware advisory data.
set -euo pipefail
img=$1 gate=${2:-}
case $gate in '' | --gate) ;; *) echo "usage: $0 <image-ref> [--gate]" >&2; exit 2 ;; esac
out=${GITHUB_OUTPUT:-/dev/stdout} summary=${GITHUB_STEP_SUMMARY:-/dev/stderr}
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT

if ! docker scout version >/dev/null 2>&1; then
  # shortcut: pinned by hand, Renovate doesn't track this URL; bump with the release checksums.txt
  v=1.30.0 sha=bd8d24896d2aa0f9e01d25830ac53cfd416a3254f8fbfce2cb10bcd7a1afe152
  curl -fsSL -o "$t/scout.tgz" "https://github.com/docker/scout-cli/releases/download/v$v/docker-scout_${v}_linux_amd64.tar.gz"
  echo "$sha  $t/scout.tgz" | sha256sum -c --quiet -
  mkdir -p ~/.docker/cli-plugins
  tar xzf "$t/scout.tgz" -C ~/.docker/cli-plugins docker-scout
fi

docker scout cves "$img" --only-fixed --format sarif >"$t/fixed.sarif"
docker scout cves "$img" --only-cisa-kev --format sarif >"$t/kev.sarif"

# CISA's own feed catches KEV entries Scout's data hasn't picked up yet. It lists CVE IDs
# only, so GHSA-only advisories can never match it; Scout's KEV flag still covers those.
if ! cisa=$(curl -fsSL --retry 2 --max-time 60 https://www.cisa.gov/sites/default/files/feeds/known_exploited_vulnerabilities.json |
  jq -c '[.vulnerabilities[].cveID | select(test("^CVE-[0-9]{4}-[0-9]+$"))]'); then
  echo "::warning::CISA KEV feed unavailable; using Scout's KEV data only"
  cisa='[]'
fi

res=$(jq -c --argjson cisa "$cisa" --slurpfile kevscan "$t/kev.sarif" '
  ($cisa + [$kevscan[0].runs[0].tool.driver.rules[]?.id]) as $kev
  | .runs[0] as $r
  | [ ($r.tool.driver.rules // []) | to_entries[]
      | .key as $i | .value as $rule
      | [$r.results[]? | select(.ruleIndex == $i) | .locations[]?.physicalLocation.artifactLocation.uri] as $locs
      | { id: $rule.id, sev: $rule.properties.cvssV3_severity, fix: ($rule.properties.fixed_version // ""),
          purl: $rule.properties.purls[0],
          types: [$rule.properties.purls[] | capture("^pkg:(?<t>[^/]+)/").t],
          kev: ($rule.id | IN($kev[])),
          vendored: any($locs[]; test("/pip/_vendor/")) }
      | .py = (.types[0] == "pypi" and any($locs[]; test("^/opt/az(ure-cli)?/")))  # az bundled Python
      | select(.sev == "CRITICAL" or .kev) ] as $targets
  # these values become pip arguments: no leading "-", nothing but plain names and versions
  | [ $targets[] | select(.py)
      | . + {name: (.purl | capture("^pkg:pypi/(?<n>[^@]+)@").n)}
      | . + {ok: ((.name | test("^[A-Za-z0-9][A-Za-z0-9._-]*$")) and (.fix | test("^[0-9][0-9A-Za-z.]*$")))} ] as $py
  | { targets: $targets,
      py_fixes: ([ $py[] | (select(.ok) | "\(.name)>=\(.fix)"), (select(.vendored) | "pip") ] | unique | join(" ")),
      py_rejected: [ $py[] | select(.ok | not) | "\(.name) \(.fix)" ],
      kev_fixable: ([ $targets[] | select(.kev) | .id ] | unique | join(" ")),
      kev_rebuildable: ([ $targets[] | select(.kev and (.py or any(.types[]; . == "deb" or . == "apk"))) | .id ] | unique | join(" ")),
      fixable: ($r.tool.driver.rules // [] | length) }' "$t/fixed.sarif")

jq -r '.py_rejected[] | "::warning::not auto-patching unexpected pypi name/version: \(.)"' <<<"$res"
jq -r '"py_fixes=\(.py_fixes)", "kev_rebuildable=\(.kev_rebuildable)"' <<<"$res" >>"$out"
jq -r --arg img "$img" '
  "### Docker Scout: `\($img)`", "",
  "\(.targets | length) fixable critical or CISA KEV CVEs (\(.fixable) fixable in all).",
  if (.targets | length) > 0 then
    "", "| CVE | Severity | Package | Fixed in | KEV |", "|---|---|---|---|---|",
    (.targets[] | "| \(.id) | \(.sev) | `\(.purl | sub("\\?.*"; ""))` | \(.fix) | \(if .kev then "**yes**" else "" end) |")
  else empty end, ""' <<<"$res" >>"$summary"

kev_fixable=$(jq -r .kev_fixable <<<"$res")
if [ "$gate" = --gate ] && [ -n "$kev_fixable" ]; then
  echo "::error::CISA KEV CVEs with a released fix remain in $img: $kev_fixable"
  exit 1
fi
