#!/bin/bash
# See docs/design/build.md.
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <output-dir>" >&2
  exit 2
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)/binaries"
OUT_DIR="$1"

# TODO(bassosimone): assumes that the schema-generating binaries
# already exist, which requires `.build/stage-binaries.sh`. Ideally,
# we would split/refactor `stage-binaries.sh` so that one can
# download only what they need here.

mkdir -p "${OUT_DIR}"
"${BIN_DIR}/generate-schemas-ndt7" -ndt7="${OUT_DIR}/ndt7.json"
"${BIN_DIR}/generate-schemas-annotation2" -ann2="${OUT_DIR}/annotation2.json"
"${BIN_DIR}/generate-schemas-traceroute" \
  -scamper2="${OUT_DIR}/scamper2.json" \
  -hopannotation2="${OUT_DIR}/hopannotation2.json"
