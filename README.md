<div align="center">

<!-- logos copied from https://github.com/m-lab/measurementlab.net
(public/logo-extended-*.svg); white for dark mode -->
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/logo-white.svg">
  <img alt="Measurement Lab" src="docs/img/logo-blue.svg" width="256">
</picture>

# Bring Your Own Server (mlab-node)

**[Get started »](https://www.measurementlab.net/kb/byos-overview/)**

</div>

## About This Project

<!-- first two sentences from https://www.measurementlab.net/kb/welcome-to-mlab/ -->

Measurement Lab (M-Lab) is the world's largest open internet measurement
platform. Since 2009, M-Lab has collected billions of measurements from
users around the globe, all published as open data under a Creative
Commons license. Through the Bring Your Own Server (BYOS) program,
organizations host M-Lab measurement servers on their own machines.

This repository contains the Debian packaging of the BYOS Network
Diagnostic Tool (NDT) measurement stack. The `mlab-node` package installs
`ndt-server` and its sidecar services as `systemd` services, confined
with `systemd`'s sandboxing directives and grouped by `mlab-node.target`. The
services run the official release binaries of each component, pinned
with their checksums.

## Quick Start

If you are already familiar with installing `mlab-node` on your own
server, here's a quick refresher for the procedure:

<!-- keep in sync with docs/operator/installing.md, "Adding the APT
Repository" and "Installing Unattended" -->

```sh
sudo install -d -m 0755 /etc/apt/keyrings
sudo curl -fsSL https://us-central1-apt.pkg.dev/doc/repo-signing-key.gpg \
    -o /etc/apt/keyrings/artifact-registry.asc
sudo tee /etc/apt/sources.list.d/mlab-node.sources <<'EOF'
Types: deb
URIs: https://packages.measurementlab.net/ar
Suites: mlab-node
Components: main
Signed-By: /etc/apt/keyrings/artifact-registry.asc
EOF
sudo apt update

sudo debconf-set-selections <<EOF
mlab-node mlab-node/api-key password <api key>
mlab-node mlab-node/iata string lhr
mlab-node mlab-node/uplink string 10g
mlab-node mlab-node/type select physical
mlab-node mlab-node/unattended-upgrades boolean true
EOF
sudo env DEBIAN_FRONTEND=noninteractive apt install mlab-node

systemctl status mlab-node.target
```

Otherwise, read the [operator documentation](docs/operator/README.md).

## Documentation

<!-- keep in sync with docs/README.md -->

- *operators*: read the [BYOS overview](https://www.measurementlab.net/kb/byos-overview/)
  first, then the [operator documentation](docs/operator/README.md);
  on an installed node, see `man 7 mlab-node`

- *maintainers*: see the [maintainer documentation](docs/maintainer/README.md)

- *everyone*: see the [design documents](docs/design/README.md) for how
  the package works and why

- *contributors* (including AI agents): see [CLAUDE.md](CLAUDE.md) for
  the repository conventions

## Repository Layout

- `root/`: files installed as they are; `root/foo/bar` is installed
  as `/foo/bar`

- `debian/`: Debian packaging (control file, maintainer scripts,
  debconf, sysusers, tmpfiles)

- `.build/`: scripts and pinned component versions used to build,
  publish, and test-deploy the package

- `.github/workflows/`: CI

- `docs/`: documentation

## License

The packaging in this repository is Apache-2.0. Each bundled component
keeps its own upstream license, listed in [`debian/copyright`](debian/copyright)
(installed as `/usr/share/doc/mlab-node/copyright`).

```
SPDX-License-Identifier: Apache-2.0
```
