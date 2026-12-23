#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export LC_ALL=C.UTF-8 MAUDE_LIB="${MAUDE_LIB:-/opt/maude}"
exec python3 scripts/check.py "$@"
