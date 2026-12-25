#!/usr/bin/env bash
# Fails closed unless every required job finished with "success".
#
# Inputs are read from the environment and treated purely as data:
#   REQUIRED_JOBS  whitespace-separated job IDs the caller expects in `needs`
#   NEEDS_JSON     the caller's toJSON(needs)
set -euo pipefail

fail() {
  echo "::error title=CI result::$1"
  exit 1
}

required_raw="${REQUIRED_JOBS-}"
needs_json="${NEEDS_JSON-}"

# Split on whitespace without globbing.
set -f
read -r -a required <<< "${required_raw}"
set +f

if [ "${#required[@]}" -eq 0 ]; then
  fail "No required jobs are configured (required-jobs is empty)."
fi

for job in "${required[@]}"; do
  if ! [[ "${job}" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ ]]; then
    fail "Invalid job ID in required-jobs: '${job}'."
  fi
done

duplicates="$(printf '%s\n' "${required[@]}" | LC_ALL=C sort | uniq -d | paste -sd ' ' -)"
if [ -n "${duplicates}" ]; then
  fail "Duplicate job ID(s) in required-jobs: ${duplicates}."
fi

if [ -z "${needs_json//[[:space:]]/}" ] || ! jq empty >/dev/null 2>&1 <<< "${needs_json}"; then
  fail "needs-json is not valid JSON."
fi

if ! jq -e 'type == "object" and all(.[]; type == "object")' >/dev/null <<< "${needs_json}"; then
  fail "needs-json must be a JSON object mapping job IDs to objects (use \${{ toJSON(needs) }})."
fi

declared="$(jq -r 'keys | join(" ")' <<< "${needs_json}")"
expected="$(printf '%s\n' "${required[@]}" | LC_ALL=C sort | paste -sd ' ' -)"

if [ "${declared}" != "${expected}" ]; then
  missing="$(comm -13 <(jq -r 'keys[]' <<< "${needs_json}" | LC_ALL=C sort) \
    <(printf '%s\n' "${required[@]}" | LC_ALL=C sort) | paste -sd ' ' -)"
  unexpected="$(comm -23 <(jq -r 'keys[]' <<< "${needs_json}" | LC_ALL=C sort) \
    <(printf '%s\n' "${required[@]}" | LC_ALL=C sort) | paste -sd ' ' -)"
  fail "needs (${declared:-none}) does not match required-jobs (${expected}). Missing from needs: ${missing:-none}. Not in required-jobs: ${unexpected:-none}."
fi

failed=0
for job in "${required[@]}"; do
  result="$(jq -r --arg job "${job}" '.[$job].result | if type == "string" and length > 0 then . else "missing" end' <<< "${needs_json}")"
  if [ "${result}" = "success" ]; then
    echo "${job}: success"
  else
    echo "::error title=CI result::Required job '${job}' finished with '${result}' (expected 'success')."
    failed=1
  fi
done

exit "${failed}"
