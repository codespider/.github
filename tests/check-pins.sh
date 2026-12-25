#!/usr/bin/env bash
# Every non-local `uses:` must be pinned to a full 40-character commit SHA and
# carry a trailing "# vX.Y.Z" comment. Scans workflows and composite actions.
# Usage: tests/check-pins.sh [root]   (default: repository root)
set -euo pipefail

root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
status=0
checked=0

while IFS= read -r -d '' file; do
  while IFS= read -r line; do
    checked=$((checked + 1))
    ref="${line#*uses:}"
    ref="${ref#"${ref%%[![:space:]]*}"}"
    case "${ref}" in
      ./*) continue ;;
    esac
    if ! [[ "${ref}" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._/-]+@[0-9a-f]{40}[[:space:]]+#[[:space:]]*v[0-9][0-9A-Za-z.+-]*[[:space:]]*$ ]]; then
      echo "::error file=${file#"${root}"/}::Unpinned or uncommented reference: ${line}"
      status=1
    fi
  done < <(grep -E '^[[:space:]-]*uses:' "${file}" || true)
done < <(find "${root}/.github" -type f \( -path '*/workflows/*.yml' -o -path '*/workflows/*.yaml' -o -name action.yml -o -name action.yaml \) -print0)

echo "Checked ${checked} uses: reference(s)."
exit "${status}"
