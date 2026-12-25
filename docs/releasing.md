# Releasing

Releases are manual. A release is a Git tag `vX.Y.Z` on a commit that is on
`main`, plus a GitHub release. Consumers pin the commit SHA, not the tag.

## Procedure

1. Make sure `main` is green (`CI result` passed on the target commit).
2. Move "Unreleased" in `CHANGELOG.md` to `## vX.Y.Z - YYYY-MM-DD` and merge it.
3. Tag the merged commit (annotated, signed if you sign):

   ```sh
   git fetch origin
   git tag -a vX.Y.Z -m "vX.Y.Z" origin/main
   git push origin vX.Y.Z
   ```

4. Create the GitHub release from the tag with the changelog section.
5. Record the immutable SHA that consumers will pin:

   ```sh
   git rev-parse vX.Y.Z^{commit}
   gh api repos/codespider/.github/commits/vX.Y.Z --jq .sha
   ```

   Both must print the same 40-character SHA.

## Upgrading a consumer

Merge Dependabot's grouped PR, or edit each `uses:` to the new SHA and
version comment by hand. Read the changelog's "Breaking" notes first.
Required-check names (`CI result`) never change by upgrading.

## Rolling back

Revert the consumer PR, or set each reference back to the previous SHA and
comment. Old SHAs stay valid. If a release is bad, publish a fixed patch
release; do not move or delete tags that consumers may have resolved.

## Hosted verification

Local checks cannot prove hosted behaviour. After the first release verify in a
disposable or low-risk consumer: remote workflow resolution, `ci-result`
execution, failure propagation, permissions, and that Dependabot opens one
grouped PR for `codespider/.github` references (and rewrites the version
comment).
