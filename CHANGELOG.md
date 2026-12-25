# Changelog

All notable changes are recorded here. The project follows
[Semantic Versioning](https://semver.org); see the README for the v0.x
compatibility policy.

## Unreleased

## v0.1.0 - 2026-12-26

First release. Everything below is new; v0.x minor releases may contain breaking changes.

### Added

- Reusable workflows: `python-checks.yml` (runs the caller's `lock-check`, `audit`, `sync`, `check` and `build` recipes, fails when one is missing or when tracked files change), `secrets.yml` (Gitleaks, full history, redacted), `sast.yml` (Semgrep) and `zizmor.yml` (offline workflow audit).
- Composite actions: `ci-result` (single aggregate check, fails closed, 27 regression cases) and `setup-just` (pinned, checksum-verified just for x64 and arm64).
- The standard justfile contract, security-boundary notes and migration guide in the README.
- Validation CI for this repository (actionlint, ShellCheck, pin checker, action-metadata guard, just-pin consistency, zizmor), a `justfile` for maintainers, and Dependabot configuration.

### Validation

Before release the library was exercised from a private consumer repository generated from the Python Copier template, pinned by commit SHA: all four workflows, both actions, failure propagation, a missing recipe, a skipped required job, a superseded run, and `setup-just` on x64 and arm64. See "Integration validation" in the README.
