# Releasing

This file explains how to maintain `debian/changelog` and how to
publish a release. See [build](../design/build.md) for how versions
and channels work.

## Changelog Entries

- the top entry of `debian/changelog` collects the changes for the
  next release, with distribution `UNRELEASED`

- each PR that changes the built package adds its own lines to the
  top `UNRELEASED` entry, or creates the entry if it does not exist

- PRs that do not change the built package (documentation, CI,
  build-time checks, lintian overrides) do not add lines

- write lines for someone who installs the package: what changes
  for them, not how the code changed (see the 1.1.2 entry added
  by #46)

- reviewers check that the PR updates the changelog when needed

- concurrent PRs that edit the same entry conflict; if this becomes
  frequent, consider leaving the entry to the release PR, which
  fills it from the merged PR titles (as #47 did)

## Publishing a Release

1. Open a PR that finalizes the top entry:

   - compare it with the PRs merged since the last tag (e.g.,
     `git log v1.1.2..main`), by hand or with an agent, and add
     the missing lines

   - set the version to the release version (e.g., `1.2.0`)

   - mark it released with `dch -r`, which replaces `UNRELEASED`
     with the distribution and updates the date

2. Merge the PR and wait for the `build-deb` run on `main` to pass.

3. Check that the top entry is released (this MUST NOT print
   `UNRELEASED`):

   ```sh
   git checkout main && git pull
   dpkg-parsechangelog -SDistribution
   ```

4. Publish the GitHub Release, deriving the tag from the changelog
   and targeting the commit that passed CI:

   ```sh
   gh release create "v$(dpkg-parsechangelog -SVersion)" \
     --target "$(git rev-parse HEAD)"
   ```

When the release build succeeds, the `.deb` is attached to the
GitHub Release and uploaded to `mlab-autojoin` (see
[build](../design/build.md) for the channels). It fails if the top
entry does not match the tag or is still `UNRELEASED`. Pushing a tag
alone publishes nothing.

## If the Release Build Fails

- never delete or move a tag: whoever fetched it keeps the old
  commit, and nothing tells them it moved

- if the `build` job failed, nothing was published: fix the cause,
  finalize the next patch version (e.g., `1.2.1`), and release it

- edit the notes of the failed GitHub Release to say that the
  build failed and which version replaces it

- if only a publish job failed, re-run the failed jobs

- a version that reached `mlab-autojoin` cannot change: a fix
  needs a new version

- TODO(bassosimone): consider a GitHub tag ruleset on `v*` that
  blocks deletion and updates, so the first rule is enforced
