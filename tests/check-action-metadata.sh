#!/usr/bin/env bash
# GitHub evaluates expressions in action.yml metadata (even in descriptions),
# where only a few contexts exist. Only the `runs` section may use expressions.
set -euo pipefail
root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
status=0
while IFS= read -r -d '' f; do
  head_part="$(awk '/^runs:/{exit} {print}' "${f}")"
  # shellcheck disable=SC2016  # the pattern is literal text
  if grep -q '\${{' <<< "${head_part}"; then
    echo "::error file=${f#"${root}"/}::Expression syntax in action metadata outside 'runs:' is evaluated by GitHub and will fail to load."
    status=1
  fi
done < <(find "${root}/.github" -type f \( -name action.yml -o -name action.yaml \) -print0)
exit "${status}"
