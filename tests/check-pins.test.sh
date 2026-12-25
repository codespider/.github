#!/usr/bin/env bash
# Regression tests for tests/check-pins.sh.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
checker="${here}/check-pins.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
pass=0
failures=0
sha=0123456789abcdef0123456789abcdef01234567

# expect <name> <0|1> <relative file> <uses line>
expect() {
  local name="$1" want="$2" file="$3" line="$4" root rc
  root="$(mktemp -d "${tmp}/case.XXXXXX")"
  mkdir -p "${root}/$(dirname "${file}")"
  printf 'runs:\n  steps:\n    %s\n' "${line}" > "${root}/${file}"
  bash "${checker}" "${root}" >/dev/null 2>&1
  rc=$?
  if { [ "${want}" = 0 ] && [ "${rc}" -ne 0 ]; } || { [ "${want}" != 0 ] && [ "${rc}" -eq 0 ]; }; then
    echo "FAIL ${name}: exit ${rc}, wanted ${want}"; failures=$((failures + 1))
  else
    pass=$((pass + 1))
  fi
}

good="- uses: actions/checkout@${sha} # v1.2.3"
for f in .github/workflows/a.yml .github/workflows/a.yaml .github/actions/x/action.yml .github/actions/x/action.yaml; do
  expect "pinned in ${f}" 0 "${f}" "${good}"
  expect "tag in ${f}" 1 "${f}" "- uses: actions/checkout@v4 # v4"
  expect "branch in ${f}" 1 "${f}" "- uses: actions/checkout@main # v4"
  expect "short sha in ${f}" 1 "${f}" "- uses: actions/checkout@0123456 # v4"
  expect "no comment in ${f}" 1 "${f}" "- uses: actions/checkout@${sha}"
  expect "local ref in ${f}" 0 "${f}" "- uses: ./.github/actions/x"
done
expect "reusable workflow pinned" 0 .github/workflows/a.yaml "uses: o/r/.github/workflows/w.yml@${sha} # v0.1.0"
expect "reusable workflow by tag" 1 .github/workflows/a.yaml "uses: o/r/.github/workflows/w.yml@v0.1.0 # v0.1.0"

echo "${pass} passed, ${failures} failed"
[ "${failures}" -eq 0 ]
