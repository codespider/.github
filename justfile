# Maintenance commands for the shared CI library. Needs: bash, jq, just,
# actionlint, shellcheck; `zizmor` runs through uvx.

default:
    @just --list

# Lint workflows, composite actions and scripts
lint:
    actionlint
    shellcheck .github/actions/*/*.sh tests/*.sh
    bash tests/check-pins.sh
    bash tests/check-action-metadata.sh
    bash tests/check-just-pin-sync.sh

# Run the regression tests (ci-result, pin checker, just contract)
test:
    bash tests/ci-result.test.sh
    bash tests/check-pins.test.sh
    bash tests/just-contract.test.sh

# Audit this repository's workflows (offline zizmor, same version as the shared workflow)
zizmor:
    uvx zizmor@1.33.1 --offline .

# Everything that runs without network access beyond tool downloads
check: lint test

# The complete local equivalent of the hosted validation job
ci-checks: check zizmor
