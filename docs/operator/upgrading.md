# Upgrading

This file explains how a node gets new versions of the package. See
[packaging](../design/packaging.md) for how upgrades work.

## Automatic Upgrades

- the installer asks whether to upgrade automatically (default: yes)

- if you accept, a daily `unattended-upgrade` run installs the
  distribution's security updates and new `mlab-node` versions

- `mlab-node` versions only arrive if the APT repository is
  configured, as explained in [installing](installing.md)

- the settings are in
  `/etc/apt/apt.conf.d/52mlab-node-unattended-upgrades`, which
  adds to the host's `unattended-upgrades` configuration instead of
  replacing it

- do not edit that file: every upgrade and `dpkg-reconfigure`
  rewrite it from your answer, and recreate it if you delete it

- to change your answer:

  ```sh
  sudo dpkg-reconfigure mlab-node
  ```

- if you decline, keep `mlab-node` up to date yourself: M-Lab may
  revoke the API key of a node that is not up to date

- kernel updates need a reboot, which the package does not schedule:
  reboot yourself, or set `Unattended-Upgrade::Automatic-Reboot`

- to see what the daily run did, check `/var/log/unattended-upgrades/`

## Manual Upgrades

```sh
sudo apt update
sudo apt install --only-upgrade mlab-node
```

## What an Upgrade Does

- your configuration in `/etc/mlab-node` is kept, and questions
  that already have an answer there are not asked again

- the stack restarts once, as explained in
  [operating](operating.md#stopping-and-restarting)

- to check the installed version:

  ```sh
  dpkg-query -W mlab-node
  ```
