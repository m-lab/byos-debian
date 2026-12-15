# Installing

This file explains how to install the package on a new node. See
[packaging](../design/packaging.md) for how installation works.

## Before You Start

- read the whole
  [BYOS overview](https://www.measurementlab.net/kb/byos-overview/)
  first, then come back here

- register with M-Lab, as explained under "Registration" in that
  page: M-Lab sends you an API key

- check that the machine meets the requirements in the same page

<!-- keep in sync with m-lab/measurementlab.net
src/content/kb/byos-overview.md, "Operating System" -->

- the package needs an amd64 machine running Ubuntu 24.04 or newer,
  Debian 12 (bookworm) or newer, or another Debian derivative with a
  C library at least as recent as bookworm's (see
  [build](../design/build.md#package-build))

## Adding the APT Repository

<!-- keep in sync with README.md, "Quick Start", and with
m-lab/measurementlab.net src/content/kb/byos-overview.md,
"Software Deployment" -->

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
```

- keep the `.asc` extension: the key is ASCII-armored despite its
  `.gpg` URL, and `Signed-By:` rejects it otherwise

## Installing Interactively

```sh
sudo apt install mlab-node
```

- the installer asks the questions below, with a proposed value
  where it can guess one: check the guesses

- answers are written to `/etc/mlab-node/node.env`, and the API key
  to `/etc/mlab-node/api-key.env`

| Question                        | Setting          | Proposed value                          |
|---------------------------------|------------------|-----------------------------------------|
| `mlab-node/api-key`             | `API_KEY`        | none                                    |
| `mlab-node/iata`                | `IATA`           | none                                    |
| `mlab-node/probability`         | `PROBABILITY`    | `0.1`                                   |
| `mlab-node/interface-name`      | `INTERFACE_NAME` | the default route's interface           |
| `mlab-node/uplink`              | `UPLINK`         | the interface's link speed, if known    |
| `mlab-node/ipv4`                | `IPV4`           | the address outbound traffic comes from |
| `mlab-node/ipv6`                | `IPV6`           | likewise over IPv6; optional            |
| `mlab-node/type`                | `TYPE`           | `virtual` or `physical`, as detected    |
| `mlab-node/unattended-upgrades` | none             | `true`                                  |

- the settings are explained in [configuring](configuring.md#settings),
  except for the last question, which enables unattended upgrades:
  see [upgrading](upgrading.md)

- there is no organization question: see
  [configuring](configuring.md#derived-values)

- once every required setting has a value, the installer starts
  the stack and enables it at boot

- if a required setting is empty, the stack is not started and the
  installer says which one: run `sudo dpkg-reconfigure mlab-node`
  to answer again

## Installing Unattended

<!-- keep in sync with README.md, "Quick Start" -->

- preseed the answers, then install without questions:

  ```sh
  sudo debconf-set-selections <<EOF
  mlab-node mlab-node/api-key password <api key>
  mlab-node mlab-node/iata string lhr
  mlab-node mlab-node/uplink string 10g
  mlab-node mlab-node/type select physical
  mlab-node mlab-node/unattended-upgrades boolean true
  EOF
  sudo env DEBIAN_FRONTEND=noninteractive apt install mlab-node
  ```

- questions without a preseeded answer take the proposed value

- preseeded answers only apply to the first install: once
  `/etc/mlab-node/node.env` exists, its values win

## Checking the Installation

- see [operating](operating.md#checking-the-node)
