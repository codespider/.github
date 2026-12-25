# Changelog

All notable changes are recorded here. The project follows
[Semantic Versioning](https://semver.org); see the README for the v0.x
compatibility policy.

## Unreleased

### Added

- Reusable workflows: `python-checks.yml`, `secrets.yml`, `sast.yml`,
  `zizmor.yml`.
- Composite action `ci-result` with regression tests.
- Validation CI, pin checker (workflows and actions, `.yml` and `.yaml`) with regression tests, and Dependabot configuration for this repository.
- `setup-just` composite action (pinned, checksum-verified just).
- Standard justfile contract; `python-checks.yml` now runs the caller's `lock-check`, `audit`, `sync`, `check` and `build` recipes and fails when one is missing.
- A `justfile` for maintaining this repository; hosted validation runs `just check`.
- Tests for the recipe contract and for just pin consistency.

### Changed

- `python-checks.yml` no longer hard-codes ruff, mypy, pytest or uv commands, and fails if tracked files change.
