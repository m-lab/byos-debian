#!/bin/bash
# Prints `N`, the base version of development builds.
#
# See docs/design/build.md for the definition of `N` and additional context.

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
