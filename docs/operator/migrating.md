# Migrating from Docker Compose

This file explains how to replace the Docker Compose setup
([m-lab/autonode](https://github.com/m-lab/autonode)) with the
package on the same machine. The node keeps its hostname, and the
results waiting for upload are kept.

## Before You Start

- check the operating system requirement in
  [installing](installing.md#before-you-start)

- know that the node does not serve tests from the moment you stop Docker
  Compose until the package has started: usually a few minutes

- the hostname is derived from the IATA code, the IPv4 address,
  and its AS number: keep `IATA` and `IPV4` unchanged to keep the
  hostname

- set `AUTONODE` to the directory of your autonode checkout, e.g.:

  ```sh
  AUTONODE=/opt/autonode
  ```

## Stopping Docker Compose

```sh
cd "$AUTONODE"
sudo docker compose --profile ndt --env-file env down
```

- `down` removes the containers, so they do not start again at boot

- results not yet uploaded stay in `$AUTONODE/resultsdir/ndt`: you
  move them below

## Adding the APT Repository

- follow [installing](installing.md#adding-the-apt-repository)

## (Optional) Pre-filling the Installer

- this needs Docker Compose v2.27.2 or newer: check with
  `sudo docker compose version`, and skip this section with an older
  version

- Docker Compose reads your `env` file and pre-fills the installer's
  questions with its values:

  ```sh
  cd "$AUTONODE"

  sudo docker compose --env-file env config --environment |
      awk -F= '
      BEGIN {
          q["API_KEY"] = "api-key password"
          q["IATA"] = "iata string"
          q["PROBABILITY"] = "probability string"
          q["INTERFACE_NAME"] = "interface-name string"
          q["UPLINK"] = "uplink string"
          q["IPV4"] = "ipv4 string"
          q["IPV6"] = "ipv6 string"
          q["TYPE"] = "type select"
      }
      $1 in q {
          split(q[$1], t, " ")
          print "mlab-node mlab-node/" t[1] " " t[2] " " substr($0, length($1) + 2)
      }' | sudo debconf-set-selections -u
  ```

## Installing the Package

```sh
sudo apt install mlab-node
```

- the installer asks every question: check each value against your
  `env` file, then press Enter

- the API key box looks empty: if you pre-filled, press Enter to keep
  the key; otherwise, paste the key from your `env` file

- the settings keep their names; see
  [configuring](configuring.md#settings)

- `ORGANIZATION` and `INTERFACE_MAXRATE` have no question: the node
  derives them (see [configuring](configuring.md#derived-values))

- `PROJECT`, `LOCATE_URL` and `AUTH_URL` are not needed: the
  package has the same values built in

- the last question is about unattended upgrades: see
  [upgrading](upgrading.md)

## Checking the Node

- the hostname must be the same as before:

  ```sh
  sudo cat "$AUTONODE/autonode/hostname"; echo
  sudo cat /run/mlab-node/registration/shared/hostname; echo
  ```

- then check the services as explained in
  [operating](operating.md#checking-the-node)

- if the hostname differs, check `IATA` and `IPV4` as explained in
  [configuring](configuring.md#settings)

## (Optional) Moving Results Waiting for Upload

```sh
sudo /usr/libexec/mlab-node/import-autonode-data "$AUTONODE"
```

- moves the files in `$AUTONODE/resultsdir/ndt` into
  `/var/spool/mlab-node/ndt`, with the owners and modes the package
  uses

- it is a short shell script: read it in
  [the repository](../../root/usr/libexec/mlab-node/import-autonode-data),
  or on the node, where it is the version you run:
  `less /usr/libexec/mlab-node/import-autonode-data`

- refuses to run unless `$AUTONODE` looks like an autonode checkout
  and `mlab-node-ndt-server` is running

- prints how many files are left in `$AUTONODE/resultsdir/ndt`:
  expect `0`; running it again is safe, since moved files leave
  `$AUTONODE`

- if you skip this step, removing Docker Compose deletes the results
  that were not uploaded

- the `mlab-node` package finds moved files with a periodic scan for
  files older than two hours, so their upload can take up to about
  two hours

## Removing Docker Compose

```sh
cd "$AUTONODE"
sudo docker compose --profile ndt --env-file env down --rmi all
cd / && sudo rm -rf "$AUTONODE"
```

- remove the checkout: its `env` file holds your API key

- removing Docker itself is your choice: see the "Uninstall" section
  of your distribution's page in
  [Docker's install docs](https://docs.docker.com/engine/install/)
