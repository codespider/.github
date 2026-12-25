#!/usr/bin/env bash
# Regression tests for .github/actions/ci-result/check.sh (needs bash and jq).
set -uo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/.github/actions/ci-result/check.sh"
pass=0
failures=0

# run_case <name> <expected exit: 0|1> <required-jobs> <needs-json> [expected output substring]
run_case() {
  local name="$1" want="$2" required="$3" needs="$4" want_text="${5-}" out rc
  out="$(REQUIRED_JOBS="${required}" NEEDS_JSON="${needs}" bash "${script}" 2>&1)"
  rc=$?
  if [ "${want}" = 0 ] && [ "${rc}" -ne 0 ] || [ "${want}" != 0 ] && [ "${rc}" -eq 0 ]; then
    echo "FAIL ${name}: exit ${rc}, wanted ${want}"; echo "${out}"
    failures=$((failures + 1)); return
  fi
  if [ -n "${want_text}" ] && [[ "${out}" != *"${want_text}"* ]]; then
    echo "FAIL ${name}: output lacks '${want_text}'"; echo "${out}"
    failures=$((failures + 1)); return
  fi
  pass=$((pass + 1))
}

ok='{"a":{"result":"success","outputs":{}},"b":{"result":"success","outputs":{}}}'

run_case "all succeed"            0 "a b"   "${ok}"
run_case "order is irrelevant"    0 "b a"   "${ok}"
run_case "single job"             0 "a"     '{"a":{"result":"success"}}'
run_case "hyphenated ids"         0 "lock-and-test" '{"lock-and-test":{"result":"success"}}'
run_case "one failure"            1 "a b"   '{"a":{"result":"success"},"b":{"result":"failure"}}' "'b' finished with 'failure'"
run_case "multiple failures"      1 "a b"   '{"a":{"result":"failure"},"b":{"result":"failure"}}' "'a' finished"
run_case "cancelled"              1 "a b"   '{"a":{"result":"success"},"b":{"result":"cancelled"}}' "'cancelled'"
run_case "skipped"                1 "a b"   '{"a":{"result":"skipped"},"b":{"result":"success"}}' "'skipped'"
run_case "unknown result"         1 "a"     '{"a":{"result":"weird"}}' "'weird'"
run_case "missing result field"   1 "a"     '{"a":{"outputs":{}}}' "'missing'"
run_case "empty result string"    1 "a"     '{"a":{"result":""}}' "'missing'"
run_case "non-string result"      1 "a"     '{"a":{"result":true}}' "'missing'"
run_case "empty required"         1 ""      "${ok}" "No required jobs"
run_case "whitespace required"    1 "   "   "${ok}" "No required jobs"
run_case "duplicate required"     1 "a a b" "${ok}" "Duplicate"
run_case "missing needs entry"    1 "a b c" "${ok}" "Missing from needs: c"
run_case "extra needs entry"      1 "a"     "${ok}" "Not in required-jobs: b"
run_case "empty needs"            1 "a"     '{}' "Missing from needs: a"
run_case "invalid json"           1 "a"     '{not json' "not valid JSON"
run_case "empty json input"       1 "a"     '' "not valid JSON"
run_case "json array"             1 "a"     '[{"result":"success"}]' "must be a JSON object"
run_case "json string"            1 "a"     '"success"' "must be a JSON object"
run_case "json null"              1 "a"     'null' "must be a JSON object"
run_case "entry not an object"    1 "a"     '{"a":"success"}' "must be a JSON object"
run_case "bad job id"             1 'a;b'   '{"a;b":{"result":"success"}}' "Invalid job ID"
run_case "glob is not expanded"   1 "*"     "${ok}" "Invalid job ID"
# shellcheck disable=SC2016  # the single quotes are the point of this case
run_case "injection is data only" 1 '$(touch /tmp/ci-result-pwned)' "${ok}" "Invalid job ID"

if [ -e /tmp/ci-result-pwned ]; then
  echo "FAIL injection: command substitution executed"; rm -f /tmp/ci-result-pwned
  failures=$((failures + 1))
fi

echo "${pass} passed, ${failures} failed"
[ "${failures}" -eq 0 ]
