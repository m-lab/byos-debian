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

## Settings

- `API_KEY` (in `api-key.env`): the key M-Lab sends you after
  registration; required

- `IATA`: the 3-letter IATA code of the large international
  airport serving the node's metropolitan area, in either case
  (e.g., `lhr`); required

  - M-Lab names its metros after airports: pick the largest
    airport, not the closest airfield

  - the code must exist in the
    [ip2location IATA/ICAO list](https://github.com/ip2location/ip2location-iata-icao/):
    if unsure, ask M-Lab

- `PROBABILITY`: the probability, between 0 and 1, that M-Lab's
  Locate service picks the node for a client in its metro; required

  - 1 means as likely as any other M-Lab node in the metro

  - start from `0.1`, the proposed value, and increase it as you
    learn how much traffic the node can handle

  <!-- keep in sync with m-lab/measurementlab.net
  src/content/kb/byos-overview.md, "Test Volume and Probability" -->

  - the Locate service picks nodes by the client's location only,
    not by network or latency: clients come from every network near
    the node, including yours, and lowering the probability affects
    them all

- `INTERFACE_NAME`: the network interface that measurement traffic
  leaves through (e.g., `eth0`); required

  - ndt-server watches its transmit rate: see `UPLINK`

- `UPLINK`: the uplink speed, as an integer followed by `g`
  (gigabits per second, e.g., `10g`); required

  <!-- keep in sync with m-lab/measurementlab.net
  src/content/kb/byos-overview.md, "Network" -->

  - the minimum is the greater of 1g and twice the fastest consumer
    connection available locally (e.g., 2g where 1 Gbit/s consumer
    connections exist); 10g is preferred

  - ndt-server refuses new tests above a rate derived from it: see
    [derived values](#derived-values)

- `IPV4`: the public IPv4 address clients reach the node at;
  required

- `IPV6`: the public IPv6 address clients reach the node at; empty
  if the node is not reachable over IPv6

- `TYPE`: `physical` for a bare-metal machine dedicated to M-Lab,
  `virtual` for a virtual machine; required

- unattended upgrades are an installer question, not a setting: see
  [upgrading](upgrading.md)

## Derived Values

These values are not settings: the node derives them, and you
cannot set them in `node.env`.

- the transmit rate above which ndt-server refuses new tests,
  derived from `UPLINK` each time ndt-server starts:

  - 70% of `UPLINK`, up to 10g (e.g., 1g gives 700 Mbit/s, and
    10g gives 7 Gbit/s)

  - `UPLINK` less 3 Gbit/s, above 10g (e.g., 40g gives 37 Gbit/s)

  - to check it: `sudo cat /run/mlab-node/maxrate.env`

- the organization, which the node learns from its registration

  - to check it: `sudo cat /run/mlab-node/metadata/registration.env`
