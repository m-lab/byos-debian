# Components

This file explains how to change the version of a component shipped
in the package. See [build](../design/build.md) for why components
are pinned and how schemas are checked.

## Where Pins Live

- `.build/components.env` pins every component to a version and a
  sha256

- the build fails if a download does not match its sha256

## Bumping an M-Lab Component

- change the tag in each `RELEASE_BINARIES` line of the component
  (e.g., `ndt-server` and `generate-schemas-ndt7` share a tag)

- copy each sha256 from the `checksums.txt` attached to the
  component's GitHub release

- when bumping `uuid-annotator`, also update the tag in
  `ASNAMES_URL`, and set `ASNAMES_SHA256` to the `sha256sum` of
  the file at the new URL

- when bumping `traceroute-caller`, also update `SCAMPER_URL`
  and `SCAMPER_SHA256` in the same way, and check whether
  `SCAMPER_DIST` changed

## Bumping node_exporter

- set `NODE_EXPORTER_VERSION` (no `v` prefix)

- copy `NODE_EXPORTER_SHA256` from the `sha256sums.txt` of the
  Prometheus release, for the `linux-amd64` tarball

## Updating Schemas

- if the build fails because the schemas differ, stage the
  binaries (optional if the failed build already staged them
  under `binaries/`) and regenerate the schemas:

  ```sh
  .build/stage-binaries.sh  # optional: see above
  .build/generate-schemas.sh root/usr/share/mlab-node/schemas
  ```

- commit the schema diff in the same PR as the bump

## Before Opening the PR

- when the scamper tarball changes, check that the scamper stanza
  in `debian/copyright` (holders, licenses) still matches

- add a changelog line, as explained in [releasing](releasing.md)

- build locally or wait for CI, as explained in
  [building](building.md)
