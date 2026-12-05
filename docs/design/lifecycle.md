---
status: living
refs:
- architecture.md
- privsep.md
---

# Lifecycle

This file documents how `mlab-node.target` starts, stops and
restarts. See the [architecture](architecture.md) for what each
service does.

## Overview

- Services are bound together by a specific start-stop model
  that tries to mimic what happens with Kubernetes

- There is a pattern to wait for sockets to become ready

- The "readiness" of the whole node is bound to the availability
  of a fresh registration from the Autojoin API

- We have specific rules for restarting the whole node, to
  allow in-progress tests to terminate

## Start-Stop Model

The following model captures the main patterns the bound the
lifecycle of the units to each other:

```
// Note: we omit the `mlab-node-` prefix and the `.service` suffix
// when naming units, for simplicity.

SUPERVISED(
    heartbeat,
    jostler,
    node-exporter,
    ndt-server,
    register,
    traceroute-caller,
    uuid-annotator,
)

REGISTRATION_GATE(
    heartbeat,
    jostler,
    ndt-server,
    traceroute-caller,
    uuid-annotator,
)

ADVERTISED_ONLY_WHILE(
    ndt-server,
    uuid-annotator,
    traceroute-caller,
    jostler,
)
```

The following sections explain the meaning of each rule.

### SUPERVISED

The meaning of `SUPERVISED(u)` is that `u` starts and stops with
`mlab-node.target` and, while the target is up, `systemd` restarts
it forever, like a container in a Kubernetes pod.

`SUPERVISED(u)` generates the following text in `u.service`:

```
[Unit]
PartOf=mlab-node.target

[Service]
Restart=always
```

and the following text in `mlab-node.target`:

```
[Unit]
Upholds=u.service
```

This is the meaning of the directives:

- `Upholds=u`: constantly restarts `u.service` if necessary
   as long as `mlab-node.target` is active.

- `PartOf=mlab-node.target`: stopping or restarting `mlab-node.target`
   also stops or restart `u.service`.

- `Restart=always`: whenever the process exits, `systemd`
  will restart it, regardless of why it exited.

**TODO(bassosimone)**: `Restart=always` seems to be redundant
considering that we are using `Upholds=u`.

### REGISTRATION\_GATE

The meaning of `REGISTRATION_GATE(u)` is that `u` is active only
while `register-ready` is active. In turn, `register-ready` is
active when the node has a valid registration.

`REGISTRATION_GATE(u)` generates the following text in `u.service`:

```
[Unit]
BindsTo=mlab-node-register-ready.service
After=mlab-node-register-ready.service
```

Using `BindsTo=` and `After=` together causes `u.service` to be active
if and only if `mlab-node-register-ready.service` is also active.

### ADVERTISED\_ONLY\_WHILE

The meaning of `ADVERTISED_ONLY_WHILE(u...)` is that `heartbeat` is
active only while every `u` is active. `heartbeat` is what makes
Locate send clients to the node, so the node is out of rotation
whenever one of the `u` is down.

`ADVERTISED_ONLY_WHILE(u...)` generates the following text in
`heartbeat.service`:

```
[Unit]
BindsTo=u.service...
After=u.service...
StartLimitIntervalSec=0
```

and the following text in each `u.service`:

```
[Unit]
Upholds=mlab-node-heartbeat.service

[Service]
ExecStartPost=/bin/sleep 10
```

This is the meaning of the directives:

- `BindsTo=` and `After=`: as in `REGISTRATION_GATE`, `heartbeat`
  is active if and only if every `u` is active.

- `Upholds=mlab-node-heartbeat.service`: as in `SUPERVISED`,
  make sure that `heartbeat` is up when `u` is up, provided that
  all the other `u` that also uphold are up.

- `ExecStartPost=/bin/sleep 10`: `u` becomes active only after
  running for 10s. So a `u` that crashes at start-up never becomes
  active, and `heartbeat` stays down instead of starting and
  stopping over and over.

- `StartLimitIntervalSec=0`: `heartbeat` stops and starts with
  every `u`, so `systemd` must never refuse to start it because it
  started too often.

## Socket Wait

Some services connect to a Unix socket that another service
creates. They wait for it with:

```
[Service]
ExecStartPre=/usr/libexec/mlab-node/wait-socket SOCKET...
```

The script checks every second until every socket exists. If they
do not appear within 60s, it fails, so the service fails to start
and `SUPERVISED` starts it again later.

## Registration Gate

`register` refreshes the node's registration with the Autojoin API about
every hour. After 3h without one, the Autojoin API drops the node's DNS
record. `register-ready` is active while the last registration is less
than 2h old. This section explains how we implement this.

A minimal `mlab-node-register-ready.service` contains these directives:

```
[Unit]
PartOf=mlab-node.target
Wants=mlab-node-register.service
After=mlab-node-register.service
StartLimitIntervalSec=0

OnFailure=mlab-node-register-restart.service

[Service]
ExecStartPre=/usr/libexec/mlab-node/registration-gate wait
ExecStart=/usr/libexec/mlab-node/registration-gate watch
TimeoutStartSec=infinity
```

The `PartOf=`, `Wants=`, `After=`, and `StartLimitIntervalSec=` directives
have already been discussed. The novel parts are:

1. `mlab-node-register-restart.service` is invoked `OnFailure=` of the
   `registration-gate` shell script

2. the `ExecStartPre=` waits for the registration to exist and the
   `ExecStart=` watches for the registration to be fresh

3. `TimeoutStartSec=infinity` so that we can `wait` for an infinite
   amount of time here, rather than for the default (90s)

The `mlab-node-register-restart.service` is also simple. It boils down
to `systemctl --no-block try-restart mlab-node-register.service`. The
`try-restart` only has effect if the unit is running.

The remaining complexity is documenting what `wait` and `watch`
morally do (the actual implementation is more complex):

1. `wait` polls the `/ready` API until it returns success and
   the `mtime` of the `/run/mlab-node/registration/shared/hostname`
   file is less than two hours ago

2. `watch` exits `1` when the `mtime` of the same file becomes
   older than two hours ago

Note that when `mlab-node-register-ready` fails, the related units
go down because of `REGISTRATION_GATE`, and `register` eventually
restarts. `SUPERVISED` then starts the related units again, which
runs `register-ready` again, and it blocks in `wait`.

<!-- Everything else below here is unnecessary -->

## Design Rules

### STACK

- `mlab-node.target` is the single handle for the whole stack:
  starting it starts everything, stopping or restarting it stops or
  restarts everything.

- The target is the only unit with an `[Install]` section
  (`WantedBy=multi-user.target`), so it is what starts at boot.

### SUPERVISED(u...)

- Meaning: `u` runs with the stack and is restarted forever, like a
  container in a Kubernetes pod. Other services restarting do not
  affect it.

- Built from: `MEMBER(u)`.

### REGISTRATION_GATE

- Meaning: `register-ready` is active exactly while the node holds a
  fresh registration.

- Built from:

   - `CONDITION(register-ready, register, registration-gate)`;

   - `REMEDY(register-ready, register-restart, register)`: when the
     registration goes stale, `register` gets a `try-restart`, in case
     it is hung rather than crash-looping.

- Details in [Registration Gate](#registration-gate).

### NEEDS_REGISTRATION(u...)

- Meaning: `u` is supervised, but runs only while the node holds a
  fresh registration. `u` waits, without a timeout, for the first
  registration, and all the `u` stop together when it goes stale.

- Built from: `MEMBER(u)` and `BIND(u, register-ready)`.

- When the registration goes stale:

   1. `register-ready` fails, so every `u` stops (`BIND`);

   2. `register-restart` restarts `register` (`REMEDY`);

   3. the target starts every `u` again (`MEMBER`), which starts
      `register-ready`, which waits for the next registration.

### ADVERTISED_ONLY_WHILE(u...)

- Meaning: `heartbeat` runs only while every `u` has been up for at
  least 10s. `heartbeat` is what makes Locate send clients to the
  node, so the node is out of rotation whenever one of the `u` is
  down.

- Built from:

   - `BIND(heartbeat, u)`, with re-arm: each `u` also has `Upholds=` on
     `heartbeat`;

   - `READY_WINDOW(u, 10s)`;

   - `RESTARTS_OFTEN(heartbeat)`: it stops and starts with every `u`.

- Per the unit comment, `heartbeat` reports score 0 to Locate when it
  stops.

- Why the ready window: without it, a `u` in a start-up crash loop
  would make `heartbeat` start and stop over and over.

- Why the re-arm: per the unit comments, the target's attempt to start
  `heartbeat` is dropped when it collides with a stop job of a `u`
  (`systemctl stop`), and nothing retries once the `u` is back.

## Primitives

What each primitive writes, and what the directives mean
(`systemd.unit(5)`, `systemd.service(5)`). `Upholds=` needs systemd
249 (as declared in `debian/control`).

### MEMBER(u)

- Into `u`:

   - `PartOf=mlab-node.target`: stopping or restarting the target stops
     or restarts `u` (one-way: starting the target does not start `u`);

   - `Restart=always` and `RestartSec=5s`: when the process exits,
     systemd starts it again.

- Into the target: `Upholds=u`. Starting the target starts `u`, and
  while the target is active systemd starts `u` again whenever it finds
  it inactive or failed.

- `Restart=` covers a process that exits. `Upholds=` covers a unit
  that is inactive or failed for any other reason, such as a failed
  setup step or a stop caused by `BIND`.

### BIND(dep, u)

- Into `dep`:

   - `BindsTo=u`: `dep` is stopped whenever `u` leaves the active
     state, for any reason. Starting `dep` also starts `u`;

   - `After=u`: `dep` starts only once `u` is active, and on stop `dep`
     stops before `u`.

- `BIND` does not start `dep` again: that is `MEMBER`'s job. So `BIND`
  is only used together with `MEMBER`.

- Re-arm variant: also writes `Upholds=dep` into `u`.

### READY_WINDOW(u, sec)

- Into `u`: `ExecStartPost=/bin/sleep sec`.

- systemd marks `u` active only after `ExecStartPost=` returns. If the
  process exits before, the start fails and `Restart=` tries again. So
  a `u` in a start-up crash loop is never active, and units bound to it
  stay down.

### CONDITION(u, producer, cmd)

- Into `u`:

   - `ExecStartPre=cmd wait` with `TimeoutStartSec=infinity`: waits
     for the condition. Until then `u` is `activating`, and units bound
     to it wait;

   - `ExecStart=cmd watch`: exits with an error once the condition no
     longer holds. `u` fails, and units bound to it stop;

   - `Wants=producer` and `After=producer`;

   - `PartOf=mlab-node.target` and `StartLimitIntervalSec=0`.

- No `Restart=`: the units bound to `u` start it again when the target
  restarts them.

### REMEDY(cond, remedy, victim)

- Into `cond`: `OnFailure=remedy`.

- Into `remedy`: `Type=oneshot` and `ExecStart=/bin/systemctl
  --no-block try-restart victim`.

- `remedy` is the only unit not `PartOf=` the target.

## Per-Service Details

- `SETUP(service, step)`: `step` is a one-shot that must succeed before
  `service` starts.

   - Into `step`: `Type=oneshot`, `RemainAfterExit=yes`,
     `PartOf=mlab-node.target`.

   - Into `service`: `Requires=step` and `After=step`. If `step` fails,
     `service` does not start; the target starts `service` again later
     (`MEMBER`), which runs `step` again.

- `STARTS_AFTER(u, peer)`: `Wants=peer` and `After=peer`. Ordering
  only: `u` is not stopped when `peer` stops or restarts.

- `WAIT_SOCKETS(u, sockets...)`: `ExecStartPre=wait-socket PATH...`
  (at most 60s). `After=` only orders process starts, not socket
  creation. `traceroute-caller` waits for the `uuid-annotator` socket
  without being ordered after `uuid-annotator`.

- `DRAIN(u, drain, timeout)`: see [ndt-server Drain](#ndt-server-drain).

- `RESTART_SEC(u, sec)`: overrides `MEMBER`'s 5s.

- `RESTARTS_OFTEN(u)`: `StartLimitIntervalSec=0`, so systemd never
  refuses to start `u` because it started too often. `register` exits
  on any registration error, so it restarts often.

- `NEEDS_NETWORK(u)`: `Wants=` and `After=` on
  `network-online.target`.

## Registration Gate

`mlab-node-register-ready.service` is active exactly while the node
holds a fresh registration:

```
[Unit]
PartOf=mlab-node.target
Wants=mlab-node-register.service
After=mlab-node-register.service
OnFailure=mlab-node-register-restart.service
StartLimitIntervalSec=0

[Service]
ExecStartPre=/usr/libexec/mlab-node/registration-gate wait
ExecStart=/usr/libexec/mlab-node/registration-gate watch
TimeoutStartSec=infinity
```

- Wait (`ExecStartPre=`, `TimeoutStartSec=infinity`): `wait` blocks,
  without a timeout, until `register` reports a successful
  registration. Until then the unit is `activating`.

- Watch (`ExecStart=`): `watch` exits with an error once the
  registration has not been refreshed for 2h. The unit fails.

- Remedy (`OnFailure=`): `mlab-node-register-restart.service`, a
  one-shot, runs `systemctl --no-block try-restart` on `register`, in
  case it is hung rather than crash-looping.

- No `Restart=`: the gated services start it again when `SUPERVISED`
  restarts them. `StartLimitIntervalSec=0` lets this happen any number
  of times.

- Implemented by
  [registration-gate](../../root/usr/libexec/mlab-node/registration-gate):

   - `wait`: polls `register`'s `/ready` (`:8001`) and the hostname
     file, then writes `registration.env`.

   - `watch`: `register` rewrites its output files at every successful
     registration (about hourly). `watch` exits with an error once the
     hostname file has not changed for `REGISTRATION_MAX_AGE_SEC`
     (7200s, monotonic clock).

   - `/ready` alone is not enough: it turns true at the first success
     and never goes back.

   - On exit, `watch` writes the stale hostname mtime to a marker file,
     so `wait` does not accept the same stale registration again.

- The 2h threshold comes from the unit comment: by then the 2h storage
  token has expired and the Autojoin API is about to drop the node's
  DNS record (3h).

## ndt-server Drain

1. `ExecStop=` sends `SIGTERM`: `ndt-server` turns `/health`
   (`127.0.0.1:8000`) to 500, and `heartbeat` reports score 0 within
   10s, so Locate stops sending new clients.

2. `ExecStop=` then sleeps 100s, while running tests finish.

3. systemd sends its regular `SIGTERM` and `ndt-server` exits.

- 100s mirrors the k8s platform's termination grace period: 10s
  heartbeat notice, 30s Locate propagation, 60s maximum test length.

- `TimeoutStopSec=130` must exceed the 100s drain, otherwise systemd
  would kill the server mid-drain.

- The second `SIGTERM` must come from systemd, not from `ExecStop=`:
  `ndt-server` closes its signal channel after the second one, so a
  third could make it panic.

- Every stop of `ndt-server` drains: stopping the target, upgrading
  the package, removing it, and a stale registration.

## Package Operations

Details go to the packaging doc; the lifecycle part is:

- Install and reconfigure: `postinst` runs `systemctl --no-block
  restart mlab-node.target`, but only when the configuration is
  complete. Otherwise the stack is not started.

- Upgrade: the old services keep running while the new files are
  unpacked (`dh_installsystemd --no-stop-on-upgrade`), then `postinst`
  restarts the target as above.

- Remove: `prerm` stops `mlab-node.target`, so removal waits for the
  `ndt-server` drain.
