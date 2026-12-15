# Operating

This file explains how to check and control a running node. See
[lifecycle](../design/lifecycle.md) for how the services start,
stop, and restart.

## Checking the Node

```sh
systemctl status mlab-node.target
systemctl list-dependencies mlab-node.target
sudo journalctl -u mlab-node-ndt-server -f
```

- every service is a `mlab-node-*.service` unit, e.g.
  `mlab-node-register`, `mlab-node-heartbeat`,
  `mlab-node-ndt-server`

- list them, with their state:

  ```sh
  systemctl list-units --all 'mlab-node*'
  ```

## Stopping and Restarting

```sh
sudo systemctl stop mlab-node.target
sudo systemctl restart mlab-node.target
```

- stopping or restarting takes about 2 minutes: the node stops
  getting new clients, and ndt-server waits 100 seconds for running
  tests to finish

## What Happens on Failures

The stack recovers on its own: you do not need to restart it.

- a long-running service that exits is restarted after a few seconds, forever,
  and the other services keep running

- while ndt-server, uuid-annotator, traceroute-caller, or jostler
  is down, the node stops getting new clients; a service counts as
  up only after running for 10 seconds

- at start, the services wait for the first successful registration,
  with no time limit: check `sudo journalctl -u mlab-node-register`

- if the registration is not refreshed for 2 hours (e.g., M-Lab's
  servers are unreachable), ndt-server, heartbeat, uuid-annotator,
  traceroute-caller, and jostler stop, and start again once
  registration succeeds; registration and the node exporter keep
  running

## Metrics

Each service exposes Prometheus metrics on the host:

| Port | Service           |
|------|-------------------|
| 9990 | ndt-server        |
| 9991 | jostler           |
| 9992 | uuid-annotator    |
| 9993 | heartbeat         |
| 9994 | traceroute-caller |
| 9995 | node exporter     |

- the node exporter also reports the installed package version as
  `mlab_node_package_info{version="..."}`
