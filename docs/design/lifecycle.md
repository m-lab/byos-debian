---
status: living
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

## Conventions

In this file, for simplicity, we omit the `mlab-node-` prefix and
the `.service` suffix when naming units. That is, when we write
`jostler`, we typically mean `mlab-node-jostler.service`.

## Start-Stop Model

The following model captures the main patterns the bound the
lifecycle of the units to each other:

```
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

The following sections explain the meaning of each model rule.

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
  all the other `u` that also uphold are up. `mlab-node.target`
  also upholds `heartbeat`, but its start attempt is dropped when
  it collides with a stop job of `u` (e.g., `systemctl stop`), and
  nothing retries it once `u` is back.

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

The script checks every second until every socket exists. If they do
not appear within 60s, it fails, so the service fails to start and
`SUPERVISED` starts it again later.

The service that creates a socket unconditionally removes any stale
socket left by a previous run before binding:

```
[Service]
ExecStartPre=/bin/rm -f SOCKET
```

This is safe because `systemd` serializes the jobs of a unit: a new
start only runs after the previous stop has completed, so no running
instance of the service still owns `SOCKET`.

The client services also depend on the service that creates the socket, but only
through a soft dependency:

```
[Unit]
Wants=SERVER.service
After=SERVER.service
```

Starting the service also starts `SERVER.service`, and `After=` orders
the start. Unlike `Requires=` or `BindsTo=`, `Wants=` does not stop or
restart the service when `SERVER.service` stops or restarts. So, for
example, restarting `ndt-server` does not take down `uuid-annotator` or
`traceroute-caller`, which both use its events socket.

## Registration Gate

`register` refreshes the node's registration with the Autojoin API about
every hour. After 3h without one, the Autojoin API drops the node's DNS
record. `register-ready` is active while the last registration is less
than 2h old, because after 2h the storage token has expired. This
section explains how we implement this.

`register` exits on any registration error (e.g., the API or the network
is down), so it must never stop being restarted.
`mlab-node-register.service` sets `StartLimitIntervalSec=0` to make
sure of this. The other components keep running while `register`
restarts.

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
   amount of time for `ExecStartPre=`, rather than for the default (90s)

The `mlab-node-register-restart.service` is also simple. It boils down
to `systemctl --no-block try-restart mlab-node-register.service`. The
`try-restart` only has effect if the unit is running. Its purpose is
to handle a `register` that is alive but hung, which would never
refresh the registration. When `register` is crash-looping instead,
this changes nothing, since `register` restarts on its own.

The `registration-gate` script is morally equivalent to the
following simplified implementation (the script refines it, e.g.,
it does not trust the wall clock; see its comments):

```bash
max_age=7200
hfn=/run/mlab-node/registration/shared/hostname

is_ready() {
  curl -qfsSo /dev/null --max-time 5 http://localhost:8001/ready
}

is_fresh() {
  m=$(stat -c %Y "$hfn" 2>/dev/null) || return 1
  [ $(( $(date +%s) - m )) -lt "$max_age" ]
}

cmd_wait() { until is_ready && is_fresh; do sleep 2; done }

cmd_watch() { while is_fresh; do sleep 30; done; exit 1 }
```

Here are some key facts justifying the above implementation:

1. the `/ready` endpoint returns success after the first
   registration is successful and keeps doing so until the
   process exits, so `/ready` cannot be used as a proxy
   for "we have a recent-enough registration"

2. the `$hfn` file is modified after each successful registration,
   so that its `mtime` tells us how old a registration is

Note that when `mlab-node-register-ready` fails, the related units
go down because of `REGISTRATION_GATE`, and `register` eventually
restarts (e.g., because of `OnFailure=`). `SUPERVISED` then starts
the related units again, which runs `register-ready` again,
and it blocks in `wait`.

## Restart Behavior

When `ndt-server` stops, running tests should finish, and Locate
should send no new clients in the meantime.

The `mlab-node-ndt-server.service` unit implements this with:

```
[Service]
ExecStop=/bin/sh -c 'kill -s TERM "$MAINPID"; sleep 100'
TimeoutStopSec=130
```

`ndt-server` handles two `SIGTERM`s:

1. The first enables lame-duck mode: `/health` returns 500, and the
   server keeps serving.

2. The second makes the server exit.

`ExecStop=` sends the first `SIGTERM` and waits 100s. Then `systemd`
sends its own `SIGTERM` (`KillSignal=`), which is the second one.

`TimeoutStopSec=130` must exceed the 100s, otherwise `systemd` kills
the server during the drain.

Locate stops sending clients because `heartbeat` stops first:

- `heartbeat` has `BindsTo=` and `After=` on `ndt-server`
  (`ADVERTISED_ONLY_WHILE`), so `systemd` stops `heartbeat` before
  `ndt-server` (stop order is the reverse of start order; see
  `systemd.unit(5)`).

- On `SIGTERM`, `heartbeat` reports score 0 to Locate.

- So the `/health` path should not matter when `systemd` stops
  `ndt-server` (we have not tested this yet).

The 100s is the M-Lab k8s termination grace period:

- 10s for `heartbeat` to notice lame duck;

- 30s for running tests;

- 60s for Pusher and Jostler uploads.

**TODO(bassosimone)**: here `heartbeat` does not need the 10s,
so the 100s may be longer than needed.

The drain runs whenever `systemd` stops `ndt-server`: stopping or
restarting the target, package upgrade and removal, and a stale
registration. Obviously, a crash does not drain, because the process
is already gone.
