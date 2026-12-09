# Testing

This file explains how to get a change onto an M-Lab test VM. See
[build](../design/build.md) for how versions and channels work.

## Test VMs

- `autonode-deb` runs in `mlab-sandbox` and in `mlab-staging`
  (us-central1, managed by `modules/autojoin` in
  [terraform-support](https://github.com/m-lab/terraform-support))

- each VM tracks its own project's `mlab-node` APT repository: a
  systemd timer runs `apt-get install --only-upgrade mlab-node`
  every 15 minutes (`scripts/setup-autonode-deb.sh` in
  terraform-support)

- the timer only upgrades: a VM needs a first install and its
  `/etc/mlab-node/*.env` files, which a Cloud Build deploy
  (below) provides

## Testing on Staging

- merge to `main`: CI publishes a `~dev` snapshot to the
  `mlab-staging` repository, and the VM picks it up within
  15 minutes

## Testing a Branch on Sandbox

- push the branch as `sandbox-*`: a Cloud Build trigger runs
  `.build/cloudbuild.yaml`, which builds a `~wip` package and
  runs `.build/deploy.sh`

- `deploy.sh` installs the package on the VM, writes
  `/etc/mlab-node/node.env` and `/etc/mlab-node/api-key.env`,
  and restarts `mlab-node.target`

- the trigger supplies `_API_KEY` and `_PROBABILITY`

- `~wip` sorts above `~dev`, so the timer does not replace the
  branch under test with a snapshot of the same base version

- alternatively, run the `build-deb` workflow manually on the
  branch: CI publishes a `~dev` snapshot to the `mlab-sandbox`
  repository, and the VM picks it up within 15 minutes, unless
  it runs a `~wip` build

## Checking a Rollout

- node-exporter exports `mlab_node_package_info{version="..."}`

- `count by (version) (mlab_node_package_info)` shows how many
  nodes run each version

## Notes

- nodes never upload schemas: the jostler unit runs with
  `-upload-schema=false`, so schema uploads are manual and
  intentional

- TODO(bassosimone): the Cloud Build triggers are configured in
  GCP and not recorded in this repository; document where
