#!/bin/bash
#
# Prints the version that development builds (the CI's "~dev" snapshots and
# Cloud Build's "~wip" builds) append their suffix to, so they sort above the
# last release and below the next one. Run it from the source tree.
#
# If the top entry of debian/changelog is UNRELEASED, it names the next
# release and its version is used as is. Otherwise the top entry is the last
# release, and the next patch version is used: 1.2.0 gives 1.2.1.
set -euo pipefail

version="$(dpkg-parsechangelog -SVersion)"
if [ "$(dpkg-parsechangelog -SDistribution)" = "UNRELEASED" ]; then
  echo "${version}"
  exit 0
fi

if [[ ! "${version}" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "Cannot derive the next patch version from '${version}': expected X.Y.Z." >&2
  exit 1
fi
echo "${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] + 1))"
