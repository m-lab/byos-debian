# Building

This file explains how to build the package locally. See
[build](../design/build.md) for how the build works.

## When to Build Locally

- CI builds the package on every push and PR, and uploads the
  `.deb` as a workflow artifact

- build locally to iterate on a change, and use the CI artifacts
  for anything that leaves your machine: a local build depends on
  the host's glibc version, so it may not install on bookworm

## Prerequisites

- the `Build-Depends` in `debian/control`, plus `dpkg-dev`

- on bookworm, take `debhelper` from `bookworm-backports`, because
  bookworm's version is too old:

  ```sh
  sudo apt-get install -t bookworm-backports debhelper
  ```

- network access, to download the pinned components

## Building

```sh
dpkg-buildpackage -us -uc -b
```

- the `.deb` is written to the parent directory

- optionally, run the same check as CI:

  ```sh
  lintian --fail-on error ../mlab-node_*.changes
  ```

- after changing the manual page, check that `man` renders it
  without warnings (no output means no warnings):

  ```sh
  man --warnings -l root/usr/share/man/man7/mlab-node.7 >/dev/null
  ```

- downloads are cached under `binaries/.downloads/`, so a rebuild
  only fetches what changed

- delete `binaries/` to start over

## Testing an Unreleased Component

- put the binary in a directory, under the name it is staged as
  (e.g., `ndt-server`), and point `MLAB_NODE_LOCAL_BINARIES` at it:

  ```sh
  MLAB_NODE_LOCAL_BINARIES=$HOME/mlab-bin dpkg-buildpackage -us -uc -b
  ```

- staged names are the first field of each `RELEASE_BINARIES`
  line in `.build/components.env`, plus `node-exporter` and
  `scamper`

- these binaries are not checksum-verified: never ship a
  package built this way!
