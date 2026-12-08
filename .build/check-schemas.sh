#!/bin/bash
# See docs/design/build.md.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
SCHEMAS_DIR="root/usr/share/mlab-node/schemas"

WORK_DIR="$(mktemp -d "${REPO_DIR}/.build-work.XXXXXX")"
trap 'rm -rf "${WORK_DIR}"' EXIT

"${SCRIPT_DIR}/generate-schemas.sh" "${WORK_DIR}"
if ! diff -r "${REPO_DIR}/${SCHEMAS_DIR}" "${WORK_DIR}"; then
  echo "ERROR: ${SCHEMAS_DIR} does not match the pinned generators." >&2
  echo "Run: .build/generate-schemas.sh ${SCHEMAS_DIR}" >&2
  exit 1
fi
