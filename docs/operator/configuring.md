# Configuring

This file explains how to change the configuration of an installed
node. See [packaging](../design/packaging.md) for how the
configuration works.

## Where the Configuration Lives

- `/etc/mlab-node/node.env`: the settings (world-readable)

- `/etc/mlab-node/api-key.env`: the API key (`0600 root:root`)

- these files are the source of truth: see
  [upgrading](upgrading.md#what-an-upgrade-does) for what upgrades
  do with them

## Changing Settings With the Installer Questions

```sh
sudo dpkg-reconfigure mlab-node
```

- the questions are pre-filled with the current values

- answers are validated: an invalid one is explained and asked again

- leave the API key empty to keep the current one

- the stack is restarted with the new values

## Changing Settings by Hand

- edit the files, then restart the stack:

  ```sh
  sudo systemctl restart mlab-node.target
  ```

- the package only replaces the `KEY=value` lines it asks about:
  comments, edits, and extra lines survive upgrades and
  `dpkg-reconfigure`

- at every boot, `api-key.env` gets back its `0600 root:root`
  permissions, whatever you set

## Derived Values

These values are not settings: the node derives them, and you
cannot set them in `node.env`.

- the transmit rate above which ndt-server refuses new tests,
  derived from `UPLINK` each time ndt-server starts:

  - 70% of `UPLINK`, up to 10g (e.g., 1g gives 700 Mbit/s, and
    10g gives 7 Gbit/s)

  - `UPLINK` less 3 Gbit/s, above 10g (e.g., 40g gives 37 Gbit/s)

  - to check it: `cat /run/mlab-node/maxrate.env`

- the organization, which the node learns from its registration

  - to check it: `cat /run/mlab-node/metadata/registration.env`
