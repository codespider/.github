#!/usr/bin/env bash
# Exercises the "Require the standard recipes" step of python-checks.yml (the text
# between the recipe-check markers) against throw-away justfile fixtures, and
# checks how just propagates failures through aggregate recipes. Needs just.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workflow="${root}/.github/workflows/python-checks.yml"
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
pass=0
failures=0

sed -n '/# BEGIN recipe-check/,/# END recipe-check/p' "${workflow}" | sed 's/^ *//' > "${tmp}/recipe-check.sh"
[ -s "${tmp}/recipe-check.sh" ] || { echo "FAIL: recipe-check markers not found in python-checks.yml"; exit 1; }

# fixture <dir> <recipe names...>: a justfile defining each recipe as a no-op.
fixture() {
  local dir="$1"; shift
  mkdir -p "${dir}"
  : > "${dir}/justfile"
  for r in "$@"; do printf '%s:\n    @echo %s\n' "${r}" "${r}" >> "${dir}/justfile"; done
}

# expect <name> <0|1> <dir> [output substring]
expect() {
  local name="$1" want="$2" dir="$3" text="${4-}" out rc
  out="$(cd "${dir}" && bash "${tmp}/recipe-check.sh" 2>&1)"; rc=$?
  if { [ "${want}" = 0 ] && [ "${rc}" -ne 0 ]; } || { [ "${want}" != 0 ] && [ "${rc}" -eq 0 ]; }; then
    echo "FAIL ${name}: exit ${rc}, wanted ${want}"; echo "${out}"; failures=$((failures + 1)); return
  fi
  if [ -n "${text}" ] && [[ "${out}" != *"${text}"* ]]; then
    echo "FAIL ${name}: output lacks '${text}'"; echo "${out}"; failures=$((failures + 1)); return
  fi
  pass=$((pass + 1))
}

fixture "${tmp}/full" lock-check audit sync check build lint
expect "all required recipes" 0 "${tmp}/full"
fixture "${tmp}/no-build" lock-check audit sync check
expect "missing build" 1 "${tmp}/no-build" "must define: build"
fixture "${tmp}/no-audit-check" lock-check sync build
expect "several missing" 1 "${tmp}/no-audit-check" "audit check"
mkdir -p "${tmp}/none"; : > "${tmp}/none/justfile"
expect "empty justfile" 1 "${tmp}/none" "lock-check audit sync check build"
mkdir -p "${tmp}/nofile"
expect "no justfile at all" 1 "${tmp}/nofile" "must define"

# Aggregate recipes: a failing dependency fails the aggregate and stops it.
mkdir -p "${tmp}/agg"
cat > "${tmp}/agg/justfile" <<'JF'
lint:
    @exit 1
test:
    @echo test-ran
check: lint test
JF
out="$(cd "${tmp}/agg" && just check 2>&1)"; rc=$?
if [ "${rc}" -ne 0 ] && [[ "${out}" != *test-ran* ]]; then pass=$((pass + 1)); else echo "FAIL aggregate: rc=${rc} out=${out}"; failures=$((failures + 1)); fi
# A recipe invoking a missing executable fails.
printf 'build:\n    no-such-tool-xyz --version\n' > "${tmp}/agg/justfile"
(cd "${tmp}/agg" && just build >/dev/null 2>&1); rc=$?
if [ "${rc}" -ne 0 ]; then pass=$((pass + 1)); else echo "FAIL missing executable did not fail"; failures=$((failures + 1)); fi

echo "${pass} passed, ${failures} failed"
[ "${failures}" -eq 0 ]
