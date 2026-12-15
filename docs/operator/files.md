# Files

This file explains which directories and files the package owns on
the node, and what you may do with them. See
[architecture](../design/architecture.md) for what each file is
used for, and [privsep](../design/privsep.md) for owners and
permissions.

## Directories

- `/etc/mlab-node/`: your configuration

  - edit it as explained in [configuring](configuring.md)

  - back it up: it holds the API key

- `/var/lib/mlab-node/`: state that persists across reboots (the
  TLS certificates cache)

  - do not delete it: the node would request new certificates, and
    Let's Encrypt limits how often it issues them

- `/var/spool/mlab-node/`: measurement results waiting for upload

  - files are deleted after upload, so the directory stays small
    while uploads work

  - if it grows, check `sudo journalctl -u mlab-node-jostler`

  - to check its size: `sudo du -sh /var/spool/mlab-node`

- `/run/mlab-node/`: run-time data (registration data, sockets,
  derived values), created again at every boot

  - do not edit it

  - you may read some files to check derived values: see
    [configuring](configuring.md#derived-values)

- `/usr/libexec/mlab-node/`, `/usr/share/mlab-node/`: binaries and
  static data shipped by the package

  - do not edit them: upgrades replace them

## Files Outside These Directories

- `/etc/apt/apt.conf.d/52mlab-node-unattended-upgrades`: automatic
  upgrades, if enabled at install time; see
  [upgrading](upgrading.md#automatic-upgrades)

- `/usr/lib/sysctl.d/90-mlab-node.conf`: makes BBR (with `fq`) the
  default TCP congestion control for the whole host, not only for
  ndt-server

- `/usr/lib/modules-load.d/mlab-node.conf`: loads the `tcp_bbr`
  kernel module at boot

- `/usr/lib/systemd/system/mlab-node*`: the systemd units; see
  [operating](operating.md)

- `/usr/share/doc/mlab-node/`: copyright and changelog

- `/usr/share/man/man7/mlab-node.7.gz`: the `mlab-node(7)` manual
  page

## Removing the Package

```sh
sudo apt remove mlab-node
```

- stops the stack, waiting for running tests to finish

- deletes the files the package ships, and keeps your
  configuration, the state, and the results not yet uploaded:
  installing again resumes without questions

```sh
sudo apt purge mlab-node
```

- also deletes `/etc/mlab-node/`, the unattended-upgrades file,
  `/var/lib/mlab-node/`, `/var/spool/mlab-node/`, and
  `/run/mlab-node/`, plus the installer answers

- results not yet uploaded are lost

- the system users and groups (`mlab-node`, `mlab-node-ndt`,
  `mlab-node-event-socket`) stay; see
  [packaging](../design/packaging.md#remove-and-purge)
