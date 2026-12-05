---
status: living
refs:
- [architecture.md](architecture.md)
---

# Privilege Separation

This file documents how the `mlab-node` package separates privileges
between its services. See the [architecture](architecture.md) for what
each service does.

## Overview

- `ndt-server`, `traceroute-caller` and `scamper` read untrusted input from
  the internet. They run as the `mlab-node-ndt` user.

- The core services use credentials (API key, GCS credentials). They
  run as the `mlab-node` user.

- `mlab-node-ndt` cannot read the API key or the GCS credentials. The
  core services cannot read Let's Encrypt private data.

- `node-exporter` runs under a systemd `DynamicUser` and shares nothing.

- No long-running service runs as `root`.

- Access is mostly enforced through directory permissions, created at
  boot by `systemd-tmpfiles`.

## Users and Groups

Defined in [debian/mlab-node.sysusers](../../debian/mlab-node.sysusers):

- `mlab-node`: user and group for the core services.

- `mlab-node-ndt`: user and group for the measurement services. Also a
  member of the `mlab-node` group, so it can read the directories that
  `mlab-node` shares with its group.

- `mlab-node-event-socket`: group allowed to connect to `ndt-server`'s
  events socket.

Both users have `/var/lib/mlab-node` as home and `/usr/sbin/nologin`
as shell.

## Units and Identities

- `mlab-node-ndt` user:

   - `mlab-node-ndt-server.service`

   - `mlab-node-traceroute-caller.service` (and `scamper`, which it runs)

- `mlab-node` user:

   - `mlab-node-heartbeat.service`

   - `mlab-node-jostler.service` (supplementary group `mlab-node-ndt`)

   - `mlab-node-metadata.service`

   - `mlab-node-register-ready.service`

   - `mlab-node-register.service`

   - `mlab-node-uuid-annotator.service` (supplementary group `mlab-node-event-socket`)

- systemd `DynamicUser`:

   - `mlab-node-node-exporter.service`

- `root`:

   - `mlab-node-bbr.service`: runs `modprobe tcp_bbr`.

   - `mlab-node-register-restart.service`: runs `systemctl try-restart`.

   - `mlab-node-uuidprefix.service`: writes `/run/mlab-node/uuid.prefix`
     (runs with an empty capability bounding set).

   - `write-maxrate-env`: `ExecStartPre=+` of `ndt-server`, writes
     `/run/mlab-node/maxrate.env`.

- `root`-run code only writes into `root`-owned directories, never into a
  directory owned by a service user.

## Directory Permissions

Defined in [debian/mlab-node.tmpfiles](../../debian/mlab-node.tmpfiles):

- Modes follow a simple rule:

   - `0700`: only the owner reads.

   - `0750`: the group also reads and traverses.

   - `0770`: the group also creates and deletes files.

- The top-level directories (`/run/mlab-node`, `/var/lib/mlab-node`,
  `/var/spool/mlab-node` and their intermediate subdirectories) are
  `0750 root:mlab-node`. Both users can traverse them; only `root` can
  create entries in them.

- `/run/mlab-node/metadata/` (`0700 mlab-node`): read by systemd as
  `EnvironmentFile=`, so no group access is needed.

- `/run/mlab-node/registration/private/` (`0700 mlab-node`): GCS
  credentials. Not readable by `mlab-node-ndt`.

- `/run/mlab-node/registration/shared/` (`0750 mlab-node:mlab-node`):
  hostname and registration data. Readable by `mlab-node-ndt` through
  the `mlab-node` group.

- `/var/lib/mlab-node/autocert/ndt/` (`0700 mlab-node-ndt`): Let's Encrypt
  cache (certificate, private key and ACME account key). Not readable by `mlab-node`.

- `/var/spool/mlab-node/ndt/annotation2/` (`0700 mlab-node`): written
  and deleted by core services only.

- `/var/spool/mlab-node/ndt/{hopannotation2,ndt5,ndt7,scamper2}/`
  (`0770 mlab-node-ndt:mlab-node-ndt`): written by the measurement
  services. `jostler` (supplementary group `mlab-node-ndt`) deletes the
  files after upload. `ndt-server` and `traceroute-caller` run with
  `UMask=0002`, so what they create is group-writable too.

- Each unit can only write the paths listed in its `ReadWritePaths=`
  (`ProtectSystem=strict`), on top of these permissions.

## Unix Sockets

- Each socket lives in its own setgid directory. Sockets created there
  inherit the directory group. The creating service runs with
  `UMask=0002`, so the group can connect.

- `/run/mlab-node/sockets/ndt/events/` (`2750 mlab-node-ndt:mlab-node-event-socket`):

   - served by `ndt-server` (owner);

   - `traceroute-caller` connects as the owner user;

   - `uuid-annotator` connects through the `mlab-node-event-socket` group.

   - Other services in the `mlab-node` group cannot connect.

- `/run/mlab-node/sockets/ndt/uuid-annotator/` (`2750 mlab-node:mlab-node-ndt`):

   - served by `uuid-annotator` (owner);

   - `traceroute-caller` connects through the `mlab-node-ndt` group.

## Secrets

- `/etc/mlab-node/api-key.env` (`0600 root:root`): the API key.

   - Created by the `postinst`; `systemd-tmpfiles` (`z`) resets the mode
     and owner at boot.

   - Only systemd reads it, as `EnvironmentFile=` of `heartbeat` and
     `register`.

   - The `postinst` clears the key from debconf after writing it.

- `/run/mlab-node/registration/private/gcs-credentials.json`: written
  `0600` by `register`; used by `jostler` and `uuid-annotator`.

- `/var/lib/mlab-node/autocert/ndt/`: Let's Encrypt cache (certificate,
  private key and ACME account key), only accessible to `ndt-server`.

- `/etc/mlab-node/node.env` (`0644 root:root`): public node
  configuration, no secrets.

## Capabilities

- `mlab-node-ndt-server.service`: `CAP_NET_BIND_SERVICE`, to bind
  ports 80 and 443.

- `mlab-node-traceroute-caller.service`: `CAP_NET_RAW`, inherited by
  `scamper` to send and receive probes.

- Every other non-`root` unit has an empty capability bounding set.

## Hardening

- The long-running services share a common systemd sandbox:

   - `NoNewPrivileges=`, `ProtectSystem=strict`, `ProtectHome=`,
     `PrivateTmp=`;

   - `ProtectProc=invisible`: processes of other users are hidden;

   - `ProtectKernel*=`, `ProtectControlGroups=`, `ProtectClock=`,
     `ProtectHostname=`;

   - `RestrictNamespaces=`, `RestrictRealtime=`, `RestrictSUIDSGID=`,
     `LockPersonality=`, `MemoryDenyWriteExecute=`, `RemoveIPC=`;

   - `RestrictAddressFamilies=` limited to what each service uses;

   - `SystemCallFilter=@system-service`.

- Deviations:

   - `ndt-server`: adds `AF_NETLINK` (to read the interface transmit rate);
     no `PrivateDevices=`.

   - `traceroute-caller`: adds `AF_NETLINK` and `AF_PACKET`;
     `MemoryDenyWriteExecute=no` (see Known Limitations); no
     `PrivateDevices=`.

   - `uuid-annotator`: adds `AF_NETLINK`.

   - `node-exporter`: adds `AF_NETLINK` (netdev collector); no
     `ProtectProc=`, since its collectors read system-wide `/proc` files;
     no `PrivateDevices=` and no `ProtectHostname=`.

- The one-shot and gate units run as `mlab-node` or `root`
  (`mlab-node-metadata.service`, `mlab-node-register-ready.service`,
  `mlab-node-uuidprefix.service`) and use a smaller set:
  `NoNewPrivileges=`, `ProtectSystem=strict`, `ProtectHome=`,
  `PrivateTmp=`, `RestrictAddressFamilies=`, empty
  `CapabilityBoundingSet=`.

- `mlab-node-bbr.service` and `mlab-node-register-restart.service`
  are not sandboxed: they need to load a kernel module and to talk to
  `systemd`.

## Known Limitations

- The API key is passed on the command line of `heartbeat` and
  `register` (`-api-key=${API_KEY}`, `-key=${API_KEY}`):

   - Other users on the host can read it from `/proc/PID/cmdline`
     unless `/proc` is mounted with `hidepid`. The measurement services
     cannot (`ProtectProc=invisible`).

   - `heartbeat` probably also writes it to the journal on every start.
     It reads flags from environment variables too
     (`flagx.ArgsFromEnvWithLog`), and `API_KEY` is set both as a flag
     and in the environment (`api-key.env`). In that case flagx logs a
     `Not overriding flag` warning that includes both values (locate
     v0.19.1, m-lab/go v0.1.76). Not yet observed on a node.

   - `heartbeat` would work with the environment variable alone.
     `register` (autojoin v0.6.0) only reads `-key` from the command
     line, so fixing it needs an upstream change.

- `mlab-node-traceroute-caller.service` sets `MemoryDenyWriteExecute=no`,
  so the unit that parses replies from arbitrary hosts has no W^X
  protection:

   - The unit comment says it is "relaxed for the bundled scamper C
     binary"; the setting dates back to the initial packaging commit.

   - The pinned `scamper` source (`scamper-cvs-20230302`) has no `mmap`,
     `mprotect`, `PROT_EXEC` or `shmat` call, and the built binary has
     a non-executable stack and no text relocations. `traceroute-caller`
     is Go, which does not need W+X memory either.

   - So the relaxation looks unnecessary, but it has not been tested
     with `MemoryDenyWriteExecute=yes`.
