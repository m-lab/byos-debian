---
status: living
---

# Packaging

This file documents how the `mlab-node` package is installed,
configured, upgraded, and removed. See the [lifecycle](lifecycle.md)
for how the services start and stop.

## Configuration Model

The `mlab-node` configuration lives in two files, which the units
load using `EnvironmentFile=`:

- `/etc/mlab-node/node.env`: the settings (world-readable);

- `/etc/mlab-node/api-key.env`: the API key (`0600 root:root`).

The package asks for the settings with `debconf` (`debian/mlab-node.config`),
and the `postinst` writes the answers to the files. The model has these
properties:

1. The two files are the source of truth, and `debconf` is only the user
   interface. Operators may edit the files directly and then restart
   `mlab-node.target`; `dpkg-reconfigure mlab-node` does the
   same operations that a user would do manually, with the extra
   benefit that it validates the values and provides reasonable guesses.

2. The files are not `conffiles`, because the `postinst` edits them, and
   maintainer scripts must not alter `conffiles`. So `dpkg` does not remove
   them, and the `postrm` deletes them on purge.

3. The `postinst` replaces only the `KEY=value` lines it asks about:
   comments, operator edits, and extra settings survive.

4. Each question is pre-filled from, in order: the value the file
   assigns, even if empty; a value preseeded in `debconf`; a guess
   derived from the host (public addresses, default-route interface,
   link speed, virtualization). Because the `postinst` creates files
   with every key assigned, a preseeded value only matters on the
   first install. The file wins over `debconf` because `debconf` may
   still hold an answer that the operator has since removed from the
   file. A non-empty value in the file also marks the question as
   seen, so an upgrade does not ask it again.

5. Guesses run only on a fresh install and on `dpkg-reconfigure`,
   where the operator sees them. On upgrade, an empty value stays
   empty, because the operator may have left it empty on purpose
   (e.g., the host may not have IPv6). A guess that cannot decide
   leaves the value empty and never fails the installation. There is
   no guess for the IATA code: M-Lab wants the largest international
   airport of the metro, and a nearest-airport lookup proposes
   airfields, so the operator must choose.

6. The API key never stays in `debconf`. The config script does not
   load it (it reads the file only to decide whether to ask), an
   empty answer keeps the current key, and the `postinst`
   clears the `debconf` answer after writing the file.

7. Values derived from settings are not settings. For example,
   `write-maxrate-env` derives the max transmit rate from `UPLINK`
   each time `ndt-server` starts. Above this rate the node is close
   to saturating its uplink, so `ndt-server` refuses new tests: a new
   test would compete with the running ones, and all of them would
   measure less than the path allows. The rate is 70% of the uplink
   up to 10g, and the uplink less 3 Gbit/s above that (1g gives
   700 Mbit/s, 10g gives 7 Gbit/s, 40g gives 37 Gbit/s).

8. An incomplete configuration does not fail the installation. The
   `postinst` does not start the stack and lists the missing keys. This
   is the outcome of a noninteractive install of the package without
   preseeding the stack configuration.

## Start Policy

By default, `dh_installsystemd` adds snippets to the maintainer
scripts that:

1. enable at boot every unit with an `[Install]` section;

2. start every unit on install, and restart every unit after
   upgrade, waiting for each start to complete;

3. stop every unit on remove.

We keep (1), replace (2), and provide (3) ourselves.

Specifically, `debian/rules` runs:

```
dh_installsystemd --no-start --no-stop-on-upgrade
```

and the `postinst` runs `systemctl --no-block restart mlab-node.target`
on `configure`, only if the configuration is complete.

Here's why:

- The configuration may be incomplete (see above). Starting the stack
  then is pointless, and the default would start it anyway.

- Starting may take unbounded time: `register-ready` waits for a
  registration with no timeout (see the [lifecycle](lifecycle.md)).
  The default waits for each start, so it could block `dpkg` forever.
  With `--no-block`, start-up failures land in the journal instead
  of the `apt` output.

- The target is the unit of control: restarting it cycles the whole
  stack with the new binaries, units, and values, in the order the
  units define. On the first install, `restart` is just `start`.

`--no-start` alone would make `debhelper` stop every unit before
unpacking an upgrade. `--no-stop-on-upgrade` removes that stop, so
the old stack keeps running until the `postinst` restart, and an
upgrade costs one drain and one restart.

The `postinst` also runs `daemon-reload` before the restart, which
the default snippets do but `--no-start` drops. Without it, on
upgrade, the restart would use the old unit files still loaded in
`systemd`'s memory.

`--no-start` also drops (3) in the `debhelper` we build with (13.23,
from bookworm-backports). So the `prerm` stops `mlab-node.target` on
remove, and the target stops the other units (they are `PartOf=` it).
From `debhelper` 13.25, (3) is added even with `--no-start`, so the
`prerm` stop becomes redundant, and harmless, once the build uses
13.25 or later.

`--no-start` does not affect (1). Only `mlab-node.target` has an
`[Install]` section, so the `postinst` enables the target alone, and
the target pulls in the other units. The `postinst` enables it even
when the configuration is incomplete. So the `postinst` does not start
the stack, but `systemd` does at the next boot. It does not become
ready, though: `register` cannot register, so `register-ready` keeps
waiting, and the units behind the registration gate (including `heartbeat`)
never start (see [lifecycle.md](lifecycle.md)).

## Remove and Purge

Remove stops the stack, which includes the `ndt-server` drain,
and deletes the files the package ships. It keeps everything else: the
configuration files, the node state, and the `debconf` answers. So
installing the package again resumes with the same configuration,
without asking.

Purge also deletes what the package creates at run time, which
`dpkg` does not track:

- the two configuration files (they are not `conffiles`, see above);

- the unattended-upgrades snippet in `/etc/apt/apt.conf.d`;

- `/var/lib/mlab-node`, which holds the TLS certificates;

- `/var/spool/mlab-node`, which holds the results that `jostler` has
  not uploaded yet, so these results are lost;

- `/run/mlab-node`, which holds the registration data and the sockets;

- the `debconf` answers.

Removing `/var/spool/mlab-node` on `purge` is a deliberate choice: the
user has asked to remove everything and we oblige.

However, `purge` keeps the system users and groups (`mlab-node`,
`mlab-node-ndt`, `mlab-node-event-socket`). The package creates
them with `sysusers`, and `debhelper` never removes them. The
reason is that, otherwise, a newly created user could get
ownership of the files that were owned by the `mlab-node` users
via UID reuse.

## Unattended Upgrades

Nodes get new `mlab-node` releases through `unattended-upgrades`, which
the package depends on. A `debconf` question (default: yes) controls
whether the `postinst` writes this file:

```
/etc/apt/apt.conf.d/52mlab-node-unattended-upgrades
```

The file enables the daily `unattended-upgrade` run and allows two
origins: the distribution's security updates and the `mlab-node` APT
repository. `apt` merges the allowed origins across files, so the file
adds to the host's configuration and does not replace it. The file
spells out the distribution's security origins, so security updates
are covered even where the host's default list was trimmed. Answering no
deletes the file, and nothing else in the `apt` configuration changes.

An upgrade `mlab-node` package installed via `unattended-upgrades` way
follows the start policy above: one drain and one restart.

Unlike the configuration files, here `debconf` is the source of truth.
The `postinst` rewrites the `52mlab-node-unattended-upgrades` file
from the `debconf` answer on every `configure`, so also on every
upgrade. Operator edits to the file are lost, and a file the
operator deleted comes back. The file's header says so.

## Upgrade Migrations

Releases are public, so when a version stops using something that
an older version left on the node, the package must remove it
explicitly. There are three cases.

Conffiles that the package no longer ships. `dpkg` does not remove
them on upgrade, so we list them in `debian/mlab-node.maintscript`:

```
rm_conffile /etc/mlab-node/locate/verify.pub 1.1.2~
```

The version is the first one without the file. The `~` makes it
sort before every 1.1.2 pre-release, so pre-releases also remove the
file. `dpkg-maintscript-helper` keeps a copy if the operator modified
the file.

Files that the old version created at run time. `dpkg` does not track
them, so the `postinst` removes them when the old version is older
than the first version that no longer uses them. For example, it
removes `/var/lib/mlab-node/schemas` when upgrading from before
1.1.2, because the schemas now ship under `/usr/share`.

Settings that no longer exist. The `postinst` unregisters the old
`debconf` question and deletes the old line (and its comment) from
`node.env`, on every `configure`. This is the only case in which the
`postinst` touches a line it does not ask about. For example,
`INTERFACE_MAXRATE` stopped being a setting in 1.1.0.

We should remove migrations once they have been released for
more than one year. This policy assumes that operators will
answer "yes" to using `unattended-upgrades`.

## Migrating from Docker Compose

The package ships `/usr/libexec/mlab-node/import-autonode-data`,
which moves the results that Docker Compose has not uploaded yet
into the spool, so that the package uploads them. Admins may run it
once; see [migrating](../operator/migrating.md).

## systemd Version

The package depends on `systemd (>= 249)`, because the newest
directive the units use is `Upholds=`, added in systemd 249.

The dependency matters because `systemd` ignores unknown directives,
with a warning. `mlab-node.target` pulls in the other units only through
`Upholds=`, so on an older `systemd` the target would start and nothing
else would.

When a unit starts using a newer directive, we raise the version.
