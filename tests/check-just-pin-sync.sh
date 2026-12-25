#!/usr/bin/env bash
# The just version and checksum are stated in the setup-just action and (because
# a reusable workflow here cannot reference a sibling action by an immutable
# same-revision path) repeated in python-checks.yml. They must stay identical.
set -euo pipefail
root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
action="${root}/.github/actions/setup-just/action.yml"
workflow="${root}/.github/workflows/python-checks.yml"
value() { grep -E "^[[:space:]]+$1:" "$2" | head -n 1 | sed -E 's/^[^"]*"([^"]*)".*$/\1/'; }
status=0
for key in JUST_VERSION JUST_SHA256_X86_64; do
  a="$(value "${key}" "${action}")"; w="$(value "${key}" "${workflow}")"
  if [ -z "${a}" ] || [ "${a}" != "${w}" ]; then
    echo "::error::${key} differs between setup-just (${a:-unset}) and python-checks.yml (${w:-unset})."
    status=1
  fi
done
exit "${status}"
