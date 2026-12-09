---
status: living
---

# Architecture

This file documents the `mlab-node` package architecture.

## Overview

- Each component is a `systemd` service. The `mlab-node.target` target
  starts and stops the whole stack.

- The component binaries are the official upstream releases, pinned in
  `.build/components.env`. Only scamper is built from source.

- The components communicate using IPC (sockets, files, and TCP/IP).

- The package skeleton is available at [root](../../root).

## Services

Defined in [root/usr/lib/systemd/system](../../root/usr/lib/systemd/system)
and installed at `/usr/lib/systemd/system`:

- `mlab-node-bbr.service`: one-shot unit to load the `tcp_bbr` module.

- `mlab-node-heartbeat.service`: tells the Locate API that the node
  is alive and which services it offers.

- `mlab-node-jostler.service`: reads measurement results from the spool
  directory, uploads them to GCS, removes uploaded measurements.

- `mlab-node-metadata.service`: one-shot unit that writes node metadata
  meant for traceroute caller to the `/run` directory (currently unused:
  traceroute caller does not read it).

- `mlab-node-ndt-server.service`: serves ndt7 tests and saves the
  measurement results in the spool directory.

- `mlab-node-node-exporter.service`: Prometheus node exporter.

- `mlab-node-register-ready.service`: gate service that is active as long
  as the node has a valid registration with the Autojoin API.

- `mlab-node-register-restart.service`: one-shot service that restarts the
  `mlab-node-register.service` when the registration has become stale.

- `mlab-node-register.service`: registers the node with the Autojoin API
  and refreshes the registration about every hour.

- `mlab-node-traceroute-caller.service`: runs a traceroute towards the
  client at the end of each ndt7 test.

- `mlab-node-uuid-annotator.service`: annotates the IP addresses of
  each ndt7 test (geolocation, ASN) and writes the annotations to the
  spool. Also answers annotation lookups from `traceroute-caller`.

- `mlab-node-uuidprefix.service`: once per boot, writes the server
  UUID prefix (used by the NDT server) to the `/run` directory. The
  prefix is derived from the boot time (`btime` in `/proc/stat`), which
  only changes across reboots, so once per boot is enough.

- `mlab-node.target`: manages the whole node lifecycle.

## Binaries

Installed at `/usr/libexec/mlab-node/`: the admin is not supposed
to interact with the installed scripts and binaries directly.

The [root/usr/libexec/mlab-node](../../root/usr/libexec/mlab-node) directory
contains the scripts implemented in this repository:

- `gen-uuid-prefix`: run by `mlab-node-uuidprefix.service`.

- `registration-gate`: run by `mlab-node-register-ready.service` to
  determine whether there is an active registration.

- `wait-socket`: `ExecStartPre=` gate to wait for a Unix socket to
  exist before starting a service using it.

- `write-maxrate-env`: write the environment file containing the
  maximum transmit rate above which the NDT server refuses new tests.

- `write-metadata`: run by `mlab-node-metadata.service`.

- `write-registration-env`: export values derived from the
  registration as an environment file. Today that is
  `ORGANIZATION`, which jostler (GCS path) and ndt-server
  (metrics label) need. There is no organization setting: the
  organization is a property of the API key on the Autojoin side,
  and the node learns it from the hostname it is registered under
  (`<service>-<site>-<machine>.<org>.<project>.measurement-lab.org`).

Additionally installed binaries:

- `autojoin-register`: used by `mlab-node-register.service`.

- `heartbeat`: used by `mlab-node-heartbeat.service`.

- `jostler`: used by `mlab-node-jostler.service`.

- `ndt-server`: used by `mlab-node-ndt-server.service`.

- `node-exporter`: used by `mlab-node-node-exporter.service`.

- `scamper`: invoked by `traceroute-caller` to run traceroutes.

- `traceroute-caller`: used by `mlab-node-traceroute-caller.service`.

- `uuid-annotator`: used by `mlab-node-uuid-annotator.service`.

The [.build/components.env](../../.build/components.env) defines
which specific binaries to download from upstream.

The [.build/stage-binaries.sh](../../.build/stage-binaries.sh) script
downloads the binaries specified in `components.env` and builds
`scamper` from its source tarball.

## FHS Compliance

We use `/run` for data that does not need to persist across a reboot.

We use `/var/lib` for Let's Encrypt data (as opposed to `/var/cache`)
because the semantics of `/var/cache` is that the admin can wipe
it freely. However, Let's Encrypt has rate limits. Thus, wiping its
data may cause the node to stop working as intended.

## IPC

The following paths, Unix sockets and loopback HTTP endpoints are used
for inter-process communication between `mlab-node` components:

- `/run/mlab-node/maxrate.env`: maximum transmit rate, derived
  from `UPLINK`, above which `ndt-server refuses` new tests

   - written by:

      - `mlab-node-ndt-server.service` (`ExecStartPre=`)

   - read by:

      - `mlab-node-ndt-server.service`

- `/run/mlab-node/metadata/`: registration metadata

   - written by:

      - `mlab-node-metadata.service`

      - `mlab-node-register-ready.service`

   - read by:

      - `mlab-node-jostler.service`

      - `mlab-node-ndt-server.service`

- `/run/mlab-node/registration/private/`: GCS credentials

   - written by:

      - `mlab-node-register.service`

   - read by:

      - `mlab-node-jostler.service`

      - `mlab-node-uuid-annotator.service`

- `/run/mlab-node/registration/shared/`: registration
  data shared with measurement services

   - written by:

      - `mlab-node-register.service`

   - read by:

      - `mlab-node-heartbeat.service`

      - `mlab-node-jostler.service`

      - `mlab-node-ndt-server.service`

      - `mlab-node-register-ready.service`

      - `mlab-node-uuid-annotator.service`

- `/run/mlab-node/sockets/ndt/events/sock`: Unix socket where
  NDT server emits test start / done events

   - served by:

      - `mlab-node-ndt-server.service`

   - used by:

      - `mlab-node-traceroute-caller.service`

      - `mlab-node-uuid-annotator.service`

- `/run/mlab-node/sockets/ndt/uuid-annotator/sock`: Unix socket
  where uuid-annotator answers annotation lookups

   - served by:

      - `mlab-node-uuid-annotator.service`

   - used by:

      - `mlab-node-traceroute-caller.service`

- `/run/mlab-node/uuid.prefix`: UUID prefix to annotate tests

   - written by:

      - `mlab-node-uuidprefix.service`

   - read by:

      - `mlab-node-ndt-server.service`

- `/var/lib/mlab-node/autocert/ndt/`: Let's Encrypt certificate cache

   - written by:

      - `mlab-node-ndt-server.service`

   - read by:

      - `mlab-node-ndt-server.service`

- `/var/spool/mlab-node/ndt/annotation2/`: per-measurement
  IP address geolocation annotations spool

   - written by:

      - `mlab-node-uuid-annotator.service`

   - read by:

      - `mlab-node-jostler.service`

   - deleted by:

      - `mlab-node-jostler.service`

- `/var/spool/mlab-node/ndt/hopannotation2/`: per-traceroute-hop
  IP address geolocation annotations spool

   - written by:

      - `mlab-node-traceroute-caller.service`

   - read by:

      - `mlab-node-jostler.service`

   - deleted by:

      - `mlab-node-jostler.service`

- `/var/spool/mlab-node/ndt/ndt5/`: ndt5 measurements spool
  (effectively unused: ndt5 only listens on loopback)

   - written by:

      - `mlab-node-ndt-server.service`

- `/var/spool/mlab-node/ndt/ndt7/`: NDT measurements spool

   - written by:

      - `mlab-node-ndt-server.service`

   - read by:

      - `mlab-node-jostler.service`

   - deleted by:

      - `mlab-node-jostler.service`

- `/var/spool/mlab-node/ndt/scamper2/`: traceroutes spool

   - written by:

      - `mlab-node-traceroute-caller.service`

   - read by:

      - `mlab-node-jostler.service`

   - deleted by:

      - `mlab-node-jostler.service`

- `http://localhost:8000/health`: ndt-server health, which fails once
  ndt-server starts draining

   - served by:

      - `mlab-node-ndt-server.service`

   - used by:

      - `mlab-node-heartbeat.service`: reports score 0 to the Locate API
        when unhealthy

- `http://localhost:8001/ready`: register health, which succeeds after
  the first successful registration

   - served by:

      - `mlab-node-register.service`

   - used by:

      - `mlab-node-register-ready.service`: waits for the registration
        before starting the services that need it

## Static Data

The package installs the following static data:

- `/usr/share/mlab-node/asnames.ipinfo.csv`: AS names used by
  uuid-annotator (downloaded at build time).

- `/usr/share/mlab-node/html/`: static content served by `ndt-server`.

- `/usr/share/mlab-node/locate/verify.pub`: locate API token
  verification public key.

- `/usr/share/mlab-node/metrics/`: package version metric exported
  by node-exporter (generated at build time).

- `/usr/share/mlab-node/schemas/`: JSON schemas used by jostler.

- `/usr/share/mlab-node/static.env`: default environment variables
  values overridden by the local configuration in `/etc`.

- `/usr/share/mlab-node/templates/`: templates for the config
  files created in `/etc` by the postinst.

- `/usr/share/man/man7/mlab-node.7.gz`: manual page pointing
  operators to the documentation (compressed at build time).

## System Configuration

- `/usr/lib/modules-load.d/mlab-node.conf`: loads `tcp_bbr` at boot.
  `mlab-node-bbr.service` also runs `modprobe tcp_bbr`, because
  `modules-load.d` only takes effect at boot, so a fresh install would
  lack the module until the next reboot. Also, `modprobe` fails if the
  kernel cannot provide the module, and `ndt-server` (which `Requires=`
  `mlab-node-bbr.service`) does not start.

- `/usr/lib/sysctl.d/90-mlab-node.conf`: makes BBR (with `fq`) the
  default congestion control for the whole host.

## Package Configuration

Installing the package asks configuration questions ([debian/mlab-node.config](
../../debian/mlab-node.config)) and then writes the answers into the following
configuration files ([debian/mlab-node.postinst](../../debian/mlab-node.postinst)):

- `/etc/apt/apt.conf.d/52mlab-node-unattended-upgrades`: unattended
  upgrade settings (if enabled by the admin)

- `/etc/mlab-node/api-key.env`: organization API key

- `/etc/mlab-node/node.env`: public node configuration

## Deployment Variables

The following variables select the M-Lab deployment the node talks
to. They are defined in `/usr/share/mlab-node/static.env` and can be
overridden in `/etc/mlab-node/node.env`:

- `AUTH_URL`: Token Exchange API URL

- `LOCATE_URL`: Locate API URL

- `PROJECT`: the GCP project being used

## Privilege Separation

- `ndt-server`, `traceroute-caller` and `scamper` read untrusted input from
  the internet. They run as the `mlab-node-ndt` user.

- The other long-running services are core services. They use credentials
  (API key, GCS credentials). They run as the `mlab-node` user.

- `mlab-node-ndt` cannot read the API key or the GCS credentials.

- node-exporter runs under a systemd `DynamicUser` and shares nothing.

- Details in the [privsep.md](privsep.md) document.

## External Services

The `mlab-node` services use the following external services:

- Autojoin API (`https://autojoin-dot-${PROJECT}.appspot.com`)

   - used by:

      - `mlab-node-register.service`: registers the node and obtains
        its hostname

- Google Cloud Storage bucket `archive-${PROJECT}`

   - used by:

      - `mlab-node-jostler.service`: uploads measurement results

- Google Cloud Storage bucket `downloader-${PROJECT}`

   - used by:

      - `mlab-node-uuid-annotator.service`: downloads the MaxMind and
        RouteViews databases

- Let's Encrypt

   - used by:

      - `mlab-node-ndt-server.service`: obtains the TLS certificate for
        the registered hostname

- Locate API (`wss://${LOCATE_URL}`)

   - used by:

      - `mlab-node-heartbeat.service`: reports that the node is alive
        and which services it offers

- Token Exchange API (`https://${AUTH_URL}`)

   - used by:

      - `mlab-node-heartbeat.service`: exchanges the API key for a token

      - `mlab-node-register.service`: exchanges the API key for a token
        and obtains the GCS credentials

## Ports

- 80, 443 (public)

   - owned by `mlab-node-ndt-server.service`: ndt7 tests

   - used by:

      - ndt7 clients directed here by the Locate API

      - `mlab-node-heartbeat.service`: checks that the ports accept
        connections (on `localhost`) and reports score 0 to the Locate
        API otherwise

- 8001

   - owned by `mlab-node-register.service`: registration health
     check (`/ready`)

   - used by `mlab-node-register-ready.service`

   - **TODO(bassosimone)**: the port should not be public. The unit
     passes `-healthcheck-addr=:8001`, which listens on all interfaces,
     while the default (`localhost:8001`) is what we want. This is a
     bug to be fixed.

- 9990

   - owned by `mlab-node-ndt-server.service`: Prometheus metrics

   - used by M-Lab's Prometheus

- 9991

   - owned by `mlab-node-jostler.service`: Prometheus metrics

   - used by M-Lab's Prometheus

- 9992

   - owned by `mlab-node-uuid-annotator.service`: Prometheus metrics

   - used by M-Lab's Prometheus

- 9993

   - owned by `mlab-node-heartbeat.service`: Prometheus metrics

   - used by M-Lab's Prometheus

- 9994

   - owned by `mlab-node-traceroute-caller.service`: Prometheus metrics

   - used by M-Lab's Prometheus

- 9995

   - owned by `mlab-node-node-exporter.service`: Prometheus metrics

   - used by M-Lab's Prometheus

`mlab-node-register.service` announces ports 9990-9995 to the Autojoin
API (`-ports`).

**TODO(bassosimone)**: we should probably document that M-Lab's
Prometheus scrapes from GCP, so that operators can restrict ports
9990-9995 to Google's published Cloud IP ranges. A fixed scraper
address would be hard to change across many operators.
