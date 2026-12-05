---
status: living
---

# Build

This file documents how the `mlab-node` package is built and
released. See the [packaging](packaging.md) for how it is installed.

## Components

The package does not compile the M-Lab components. It ships the
official release binaries that each component's repository publishes
on GitHub, plus `node_exporter` from the official Prometheus
release. There are two reasons for this:

1. correctness: using the same binary that has already passed CI
   gates in the upstream repository

2. simplicity: we specify the build process once and there is zero
   risk of drift between `byos-debian` and upstream

`.build/components.env` pins each component to a tag and a sha256, and
the build fails if a download does not match. So the package version
fully determines which binaries a node runs, and bumping a component
is a one-line change that is easy to review.

The build also downloads, with the same pinning, two things that are
not shipped in the package but come from a component's repository:

- each component's `generate-schemas` tool, used at build time (see
  Schemas below);

- the AS-names CSV that `uuid-annotator` reads, taken from the
  pinned `uuid-annotator` tag.

`scamper` is the exception: it is C, and we build it from
source. We use the exact tarball that `traceroute-caller` vendors at
its pinned tag, so `scamper` moves together with
`traceroute-caller`. We build it with:

- `--disable-shared`, so it is a single file with no private libraries;

- `--disable-privsep`, because `scamper`'s own privilege separation
  needs to `chroot` and change user, which would conflict with
  the sandboxing that the `traceroute-caller` unit already applies;

- no OpenSSL, so the build does not depend on whether the build host
  has the OpenSSL headers.

The build rejects any binary linked against `musl`, which would not
run on the target, and a `scamper` that links to anything other than
`libc` and `libm`.

All binaries are `amd64` only.

## Schemas

`jostler` checks that the local schema of each datatype it uploads
(`ndt7`, `annotation2`, `scamper2`, `hopannotation2`) is in sync with
the schema expected in GCS. Each component publishes a
`generate-schemas` tool that prints the schemas for its datatypes.

The package generates the schemas at packaging time and ships them as
static files under `/usr/share/mlab-node/schemas`.

The schema files are committed in `root/`, so a schema change shows up in
the diff of the change that bumps the component. To keep them
in sync with the pinned components:

- `.build/generate-schemas.sh` regenerates them with the pinned
  `generate-schemas` tools;

- the package build runs `.build/check-schemas.sh`, which regenerates
  them in a temporary directory and fails if they differ from the
  committed files.

So bumping a component whose schema changed requires regenerating the
schemas in the same change, or the build fails.

## Package Build

`root/` mirrors the installed filesystem (`root/etc/...` installs
as `/etc/...`), and `debian/rules` copies it as a whole. So adding a
file to the package means adding it under `root/`. Only the build
output that is not tracked (the staged binaries and the AS-names
CSV) is listed in `debian/mlab-node.install`.

The build also generates the `mlab_node_package_info` metric from
the version being built, and `node_exporter` exports it. Because
the build writes it, the metric cannot drift from the package
version.

We build on Debian bookworm, both in CI and in Cloud Build. The
package depends on the `libc6` version it was built against, so
building on the oldest supported distribution keeps that dependency
satisfiable on every newer one.

We take `debhelper` from bookworm-backports (13.23 today), because
bookworm's 13.11.4 does not handle units under `/usr/lib/systemd/system`:
`dh_installsystemd` would silently not enable the target. Support
for units below `/usr` arrived in 13.11.6.

We use `debhelper` compat 13, where `dh_installsysusers` is not part
of the default sequence (it is from compat 14). So `debian/rules`
runs it explicitly, right after `dh_install`.

## Versions and Channels

The package is published to three Artifact Registry APT repositories,
following the M-Lab project tiers:

| Trigger                     |                  Version |      Repository |
|-----------------------------|--------------------------|-----------------|
| published GitHub release    | the tag, without the `v` | `mlab-autojoin` |
| push to `main`              | `X~dev.<run>.g<sha>`     |  `mlab-staging` |
| manual dispatch, any branch | `X~dev.<run>.g<sha>`     |  `mlab-sandbox` |

Here `X` is the top version in `debian/changelog`. A published release
also attaches the `.deb` to the GitHub release.

**TODO(bassosimone)**: the top version in `debian/changelog` is the
last release, so snapshots built after a release sort before it
(`1.1.1~dev.N` is less than `1.1.1`). They still upgrade to the next
release. PR #43 bases snapshots on the next patch version instead,
and makes release builds use the committed changelog entry, which must
match the tag. Update this section when it merges.

Only a published release reaches production. Pushing a tag alone
publishes nothing, and staging follows `main`.

Cloud Build builds a branch under test as `X~wip.<build>` and installs
it directly on the sandbox VM, without going through APT. `~wip`
sorts after `~dev` and before `X`, so the VM's periodic upgrade from
the `mlab-sandbox` repository does not replace the branch under
test. On the other VMs, Cloud Build does not install its build, and the
VM follows its project's repository.

Artifact Registry rejects a version that already exists, and the
publish script treats that as success, so re-running a failed publish
job is harmless. A version, once published, cannot change.

Publishing authenticates through M-Lab's GitHub Workload Identity
pool, without service account keys. Pull requests only build and
test the package: they never publish to Artifact Registry.
