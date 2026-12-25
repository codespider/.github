# codespider/.github

A small library of reusable GitHub Actions workflows and one composite action
for Python projects, and for any repository that wants a single stable
required check. It uses only native GitHub Actions features: no CLI, no GitHub
App, no token and no configuration language. The consumer's workflow stays
plain YAML.

The repository is public. Public and private repositories can both call it;
a private caller needs nothing beyond `uses:`.

> **Status: v0.x.** See [Versioning](#versioning) for what that promises.

## What is provided

| Component | Kind | Purpose |
|---|---|---|
| [`python-checks.yml`](.github/workflows/python-checks.yml) | reusable workflow | Installs pinned uv and just, then runs your project's standard recipes: `lock-check`, `audit`, `sync`, `check`, `build` |
| [`secrets.yml`](.github/workflows/secrets.yml) | reusable workflow | Gitleaks over the full Git history (pinned, checksum-verified, redacted) |
| [`sast.yml`](.github/workflows/sast.yml) | reusable workflow | Semgrep `p/python` + `p/secrets` |
| [`zizmor.yml`](.github/workflows/zizmor.yml) | reusable workflow | zizmor audit of the caller's workflows (offline) |
| [`ci-result`](.github/actions/ci-result/action.yml) | composite action | One always-run job that passes only if every required job succeeded |
| [`setup-just`](.github/actions/setup-just/action.yml) | composite action | Installs a pinned, checksum-verified `just` for your own custom jobs |

Every reusable workflow checks out and scans **the calling repository**, runs
with `contents: read`, and takes no secrets.

## Quick start

```yaml
# .github/workflows/ci.yml
name: CI
on:
  push:
    branches: [main]
  pull_request:

permissions:
  contents: read

concurrency:
  group: ci-${{ github.workflow }}-${{ github.event_name }}-${{ github.event.pull_request.number || github.run_id }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

jobs:
  quality:
    uses: codespider/.github/.github/workflows/python-checks.yml@<FULL_COMMIT_SHA> # vX.Y.Z
    with:
      python-version: "3.14"

  ci-result:
    name: CI result
    if: ${{ always() }}
    needs: [quality]
    runs-on: ubuntu-24.04
    timeout-minutes: 5
    permissions: {}
    steps:
      - uses: codespider/.github/.github/actions/ci-result@<FULL_COMMIT_SHA> # vX.Y.Z
        with:
          required-jobs: quality
          needs-json: ${{ toJSON(needs) }}
```

Replace `<FULL_COMMIT_SHA>` and `vX.Y.Z` with a published
[release](https://github.com/codespider/.github/releases). Always pin the
40-character commit SHA and keep the version in a trailing comment.

## Reusable workflows

All are called with
`uses: codespider/.github/.github/workflows/<file>@<sha>`.

### `python-checks.yml`

Runs on the calling repository's checkout: installs uv (pinned) and just
(pinned, SHA-256 verified), confirms the required recipes exist, then runs, in
order: `just lock-check`, `just audit`, `just sync`, `just check`,
`just build`, and finally fails if any tracked file changed. Every step is named
after its recipe, so a failure is reproduced locally by running that recipe.

| Input | Type | Default | Meaning |
|---|---|---|---|
| `python-version` | string | `""` | Passed to uv. Empty means uv uses the project's `.python-version` / `requires-python`. |
| `uv-version` | string | `0.14.0` | uv release to install. |

The just version is chosen by the release you pin; it has no input. Outputs:
none. Runner: `ubuntu-24.04`. Network: your package index and the OSV advisory
service (`uv audit`, a uv preview feature).

Dependency auditing stays inside this workflow (`just audit`) because every
project that uses it wants it and it needs the same toolchain. A project that
must not call an external advisory service in CI should keep its own job.

If your project needs a different sequence (extras, a database service, a
matrix, another runner), keep your own job: install tools with
`setup-just` and call the same recipes.

### `secrets.yml`

No inputs. Fetches the full history and runs `gitleaks git --redact`. A
`.gitleaks.toml` at the repository root is used automatically; without one the
Gitleaks default rules apply. Gitleaks 8.30.1 is downloaded from its GitHub
release and verified against a SHA-256 stored in the workflow. Network:
github.com.

### `sast.yml`

No inputs. Runs a pinned Semgrep with the `p/python` and `p/secrets` registry
rulesets, failing on any finding, with metrics off. Network: semgrep.dev
(anonymous registry rules) and PyPI. No Semgrep account is required.

### `zizmor.yml`

No inputs. Runs zizmor offline (`advanced-security: false`,
`online-audits: false`), so it needs no token and uploads nothing. Findings fail
the job. Repository-specific suppressions belong in your own
`.github/zizmor.yml`, scoped to one rule and file.

### Minimum permissions

Callers must grant `contents: read` (at workflow or job level). A caller that
grants less, for example `permissions: {}` on the calling job, cannot check out
the repository.

## The justfile contract

The shared workflows know nothing about your package layout, uv workspaces,
pytest markers or how many distributions you build. Your `justfile` does. The
workflow runs these recipe names; their meaning is fixed, their content is yours.

| Recipe | Required by | Meaning |
|---|---|---|
| `lock-check` | `python-checks.yml` | Verify the lock file is consistent. Must not modify files. |
| `audit` | `python-checks.yml` | Dependency vulnerability check. |
| `sync` | `python-checks.yml` | Install locked dependencies (never re-resolve). |
| `check` | `python-checks.yml` | Quality checks and the normal tests: lint, format-check, typecheck, test. |
| `build` | `python-checks.yml` | Build distributable artifacts. Never publish or deploy. |
| `default` | recommended | `just --list`. |
| `lint`, `format-check`, `typecheck`, `test` | recommended for Python | Building blocks of `check`. Must not modify files. |
| `format`, `lock`, `clean` | recommended | Explicit developer actions; never run in CI. |
| `test-integration`, `test-packaging`, `test-ui` | optional | Project-specific suites, run by your own jobs. |
| `secrets`, `sast`, `zizmor`, `security` | recommended | Local equivalents of the shared security workflows. |
| `ci-checks` | recommended | The local approximation of CI: `sync`, `check`, `build`, `audit`. |
| `hooks`, `dev` | optional | Developer conveniences. |

Rules that keep CI and local runs identical:

- Recipes are standalone commands, not wrappers around `curl | sh`.
- `check` must not run the same test or linter twice, and must not run the
  security suite (those run as their own jobs).
- A recipe that does not apply is left undefined. Do not define empty recipes
  that succeed; `python-checks.yml` fails when a required recipe is missing.

Single package:

```just
default:
    @just --list

# Install locked dependencies
sync:
    uv sync --locked

# Verify uv.lock is current
lock-check:
    uv lock --check

# Audit locked dependencies
audit:
    uv audit --frozen --preview-features audit-command

# Ruff lint
lint:
    uv run --locked ruff check .

# Verify formatting
format-check:
    uv run --locked ruff format --check .

# Static type checks
typecheck:
    uv run --locked mypy src tests

# Run tests
test:
    uv run --locked pytest -q

# Lint, formatting, types and tests
check: lint format-check typecheck test

# Build the sdist and wheel
build:
    uv build
```

A uv workspace changes only the implementations: `uv sync --locked
--all-packages`, `uv run --locked pytest` and `uv build --all-packages`.

### Minimal adoption without any other tooling

Add the justfile above to your project, then call the workflow from
`.github/workflows/ci.yml` as in the [Quick start](#quick-start). Nothing else
from this account is needed: no template, no CLI, no token.

### Security boundary

A pull request can change its own `justfile` and its own workflows. Therefore
the mandatory scans (`secrets.yml`, `sast.yml`, `zizmor.yml`) are separate
reusable workflows that **do not run your recipes**: they install and execute
the pinned tools themselves, so a PR cannot make them pass by redefining
`just secrets`. This is not tamper-proof: a PR can still delete a job from its
own `ci.yml`, change `.gitleaks.toml` or add exclusions. Protect `main` with a
required `CI result` check whose `required-jobs` list is reviewed (the
aggregate fails if `needs` and `required-jobs` disagree) and review changes to
`.github/` and scanner configuration with the same care as code. Workflows
triggered by untrusted forks never receive secrets from these workflows.

### Migrating from a hard-coded Python workflow

1. Add the recipes above to your `justfile`, keeping your existing commands,
   flags and offline guarantees inside them.
2. Run `just ci-checks` locally.
3. Replace your inline Python job with the `python-checks.yml` call.
4. Keep project-specific jobs and add them to `needs` and `required-jobs`.

## Composite action: `ci-result`

Keep the aggregate job **in your repository** so the check name is yours and
stays stable; branch protection matches the job name (for example `CI result`).

| Input | Required | Meaning |
|---|---|---|
| `required-jobs` | yes | Whitespace-separated job **IDs** that must all succeed |
| `needs-json` | yes | `${{ toJSON(needs) }}` |

No outputs; the step passes or fails. It needs no checkout and no token.

It fails when: `required-jobs` is empty, has duplicates or an invalid ID;
`needs-json` is not valid JSON or not an object of objects; the `needs` keys
differ from `required-jobs` (missing and unexpected jobs are named); or any
required job's result is not `success` (failure, cancelled, skipped, missing
or unknown). Inputs are read from environment variables and parsed with `jq`;
they are never interpolated into shell code.

Always pair it with `if: ${{ always() }}`; a skipped aggregate job counts as
passing in branch protection. A job that calls a reusable workflow reports
`skipped` here if it was skipped, which fails the check as intended.

## Composite action: `setup-just`

For custom jobs that run standard recipes (matrix, service containers, other
runners). No inputs: it installs the `just` version of the release you pin, for
Linux x64 or arm64, after verifying its SHA-256.

```yaml
steps:
  - uses: actions/checkout@<FULL_COMMIT_SHA> # vX.Y.Z
    with:
      persist-credentials: false
  - uses: astral-sh/setup-uv@<FULL_COMMIT_SHA> # vX.Y.Z
  - uses: codespider/.github/.github/actions/setup-just@<FULL_COMMIT_SHA> # vX.Y.Z
  - run: just sync test-integration
```

Uses `sudo` to place the binary in `/usr/local/bin`, as on GitHub-hosted
runners. A Python/uv setup action is deliberately not provided: it would only
wrap `astral-sh/setup-uv`.

### Required status check

Require the single check named `CI result` in your branch protection or
ruleset. If you rename the job's `name:`, change the ruleset at the same time.

## Security model

- Reusable workflows read only the caller's repository and request
  `contents: read`. No secrets are passed or needed (`secrets: inherit` is never
  required).
- Third-party actions are pinned to full commit SHAs with a version comment;
  `tests/check-pins.sh` enforces it in CI.
- The Gitleaks and actionlint downloads are verified against pinned SHA-256
  values.
- Checkout uses `persist-credentials: false`.
- No input is executed as a command. Inputs are typed and passed to tools as
  arguments or environment variables.
- Callers pin a full SHA of this repository; tags can move, SHAs cannot.
- No `pull_request_target`, no `continue-on-error`.
- Concurrency is left to the caller, so a reusable workflow cannot cancel its
  own caller.

Known limits: offline zizmor skips its online audits (such as impostor-commit
checks); the Semgrep registry and the OSV service are external dependencies.

### Same-repository references

`python-checks.yml` repeats the just version and checksum that `setup-just`
declares, because a reusable workflow cannot yet be validated by actionlint when
it references siblings with `$/`. `tests/check-just-pin-sync.sh` fails CI if the
two drift.

GitHub documents `$/path` as the way to reference an action or workflow in the
same repository at the exact commit being run (runner 2.336.0 or newer). The
shared workflows here are self-contained and do not call each other or the
composite action, so they do not depend on how `$/` behaves across
repositories. This repository's own CI uses `./`, because actionlint 1.7.12
does not yet parse `$/`.

## Supported environments

GitHub-hosted `ubuntu-24.04` runners on github.com. GitHub Enterprise Server
and self-hosted runners are untested.

## Versioning

One semantic version for the whole repository, published as Git tags
(`v0.1.0`, `v0.1.1`, `v0.2.0`, `v1.0.0`). Workflow files live directly in
`.github/workflows/`; there are no version directories.

- **Patch**: compatible fixes, including tool bumps that do not change what is
  checked.
- **Minor**: compatible additions (new optional inputs or workflows).
- **Major**: any change a caller must react to: removed or renamed inputs or
  files, new required permissions, stricter checks.
- **v0.x**: minor releases may contain breaking changes. They are listed under
  "Breaking" in the [changelog](CHANGELOG.md).
- **Deprecation** (from v1.0.0): a deprecated input or workflow stays for at
  least one minor release, is listed in the changelog, and is removed in the
  next major release.

The [release procedure](docs/releasing.md) covers tagging, upgrading and
rollback.

## Pinning and Dependabot

```yaml
uses: codespider/.github/.github/workflows/secrets.yml@<FULL_COMMIT_SHA> # vX.Y.Z
```

Do not use `@main`, `@v1` or `@latest`. To receive one grouped upgrade PR per
release:

```yaml
# .github/dependabot.yml
version: 2
updates:
  - package-ecosystem: github-actions
    directory: "/"
    schedule:
      interval: weekly
      day: monday
    open-pull-requests-limit: 3
    groups:
      shared-ci:
        patterns:
          - "codespider/.github*"
```

Lifecycle: a release is published; Dependabot's scheduled run in each consumer
finds it; it opens a PR changing every `codespider/.github` reference (SHA and
comment); the consumer's CI validates it; you review and merge. Nothing merges
automatically.

GitHub's documentation confirms Dependabot updates actions and reusable
workflows referenced from `.github/workflows` when `directory` is `/`. Grouping
by the `codespider/.github` dependency name and rewriting of the version
comment are expected behaviour but are not yet verified end to end for this
repository; see [hosted verification](docs/releasing.md#hosted-verification).

## Examples

### 1. Minimal Python project

See [Quick start](#quick-start).

### 2. Python with security scanning

```yaml
jobs:
  quality:
    uses: codespider/.github/.github/workflows/python-checks.yml@<FULL_COMMIT_SHA> # vX.Y.Z
    with:
      python-version: "3.14"
  secrets:
    uses: codespider/.github/.github/workflows/secrets.yml@<FULL_COMMIT_SHA> # vX.Y.Z
  sast:
    uses: codespider/.github/.github/workflows/sast.yml@<FULL_COMMIT_SHA> # vX.Y.Z
  zizmor:
    uses: codespider/.github/.github/workflows/zizmor.yml@<FULL_COMMIT_SHA> # vX.Y.Z

  ci-result:
    name: CI result
    if: ${{ always() }}
    needs: [quality, secrets, sast, zizmor]
    runs-on: ubuntu-24.04
    timeout-minutes: 5
    permissions: {}
    steps:
      - uses: codespider/.github/.github/actions/ci-result@<FULL_COMMIT_SHA> # vX.Y.Z
        with:
          required-jobs: quality secrets sast zizmor
          needs-json: ${{ toJSON(needs) }}
```

### 3. Python with custom integration tests

Add your own job beside the shared one and list it in `needs` and
`required-jobs`:

```yaml
jobs:
  quality:
    uses: codespider/.github/.github/workflows/python-checks.yml@<FULL_COMMIT_SHA> # vX.Y.Z
  integration:
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<FULL_COMMIT_SHA> # vX.Y.Z
        with:
          persist-credentials: false
      - uses: astral-sh/setup-uv@<FULL_COMMIT_SHA> # vX.Y.Z
      - uses: codespider/.github/.github/actions/setup-just@<FULL_COMMIT_SHA> # vX.Y.Z
      - run: just sync test-integration
  ci-result:
    name: CI result
    if: ${{ always() }}
    needs: [quality, integration]
    runs-on: ubuntu-24.04
    permissions: {}
    steps:
      - uses: codespider/.github/.github/actions/ci-result@<FULL_COMMIT_SHA> # vX.Y.Z
        with:
          required-jobs: quality integration
          needs-json: ${{ toJSON(needs) }}
```

### 4. Non-Python project using only `ci-result`

```yaml
jobs:
  build:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@<FULL_COMMIT_SHA> # vX.Y.Z
        with:
          persist-credentials: false
      - run: make test
  ci-result:
    name: CI result
    if: ${{ always() }}
    needs: [build]
    runs-on: ubuntu-24.04
    permissions: {}
    steps:
      - uses: codespider/.github/.github/actions/ci-result@<FULL_COMMIT_SHA> # vX.Y.Z
        with:
          required-jobs: build
          needs-json: ${{ toJSON(needs) }}
```

### 5. Private repository

Identical to the examples above. A private repository can call reusable
workflows and actions from this public repository without a token or extra
setting. The jobs run in the private repository with its own `contents: read`
token; the only traffic leaving it is the network access listed under each
workflow.

## What stays in your repository

- `.github/workflows/ci.yml`: triggers, `permissions`, `concurrency`, the jobs
  you want, and the `CI result` job (its name is your branch-protection
  contract).
- Any project-specific job (packaging tests, services, platform runners).
- `.gitleaks.toml`, `.github/zizmor.yml` and `.github/dependabot.yml`.

## Troubleshooting

- **Workflow not found / startup failure**: the `@<sha>` is not a commit of
  this repository, or the path is wrong. The path is
  `codespider/.github/.github/workflows/<file>.yml`.
- **`needs (...) does not match required-jobs (...)`**: `needs:` and
  `required-jobs:` must list the same job IDs (not display names).
- **A required job finished with `skipped`**: an `if:` or a failed dependency
  skipped it. Required jobs must not be skipped.
- **Checkout fails in a private repo**: the calling job must grant
  `contents: read`.
- **Gitleaks findings**: the log is redacted; find the commit with `gitleaks
  git` locally and rotate the secret before allow-listing anything.

## Integration validation

Before v0.1.0, the library was run from a private consumer repository generated
from a Python project template and pinned by commit SHA. Observed on
GitHub-hosted runners:

| Area | Result |
|---|---|
| Cross-repository resolution | All four workflows and both actions resolved by SHA from a private repository |
| Baseline | `python-checks`, `secrets`, `sast`, `zizmor` and `CI result` all pass |
| Failure propagation | A lint error, failing test, build-only failure, stale lock, missing recipe, secret, Semgrep finding and zizmor finding each fail their job and `CI result` |
| Mandatory-job safety | A skipped required job, and `needs` that differs from `required-jobs`, fail `CI result` |
| Tracked files | A recipe that modifies a tracked file fails `python-checks` |
| Cancellation | A superseded run is cancelled and its `CI result` does not pass |
| Tool installation | `setup-just` installs and verifies its checksum on x64 and arm64 |
| Scope | Workflows operate on the caller's repository; `CI result` needs no checkout and only read-only metadata permission |

Not validated: Dependabot upgrade PRs (they need published release tags),
GitHub Enterprise Server, self-hosted runners.

## Contributing

1. Branch from `main`; keep changes small and focused.
2. `just ci-checks` must pass (actionlint, ShellCheck, pin and metadata checks, the
   regression tests and offline zizmor). The hosted `Lint and test` job runs
   `just check`.
3. Pin any new third-party action to a full SHA with a version comment.
4. Add a CHANGELOG entry under "Unreleased".

## License

[MIT](LICENSE)
