#!/usr/bin/env bash
# Open Tamarin's web UI to step through proofs and see attack graphs.
# Usage:  bash scripts/interactive.sh               hardened STS
#         bash scripts/interactive.sh NAIVE_AUD     a naive variant
#
set -euo pipefail
cd "$(dirname "$0")/.."
VARIANT="${1:-HARDENED}"
export MAUDE_LIB="${MAUDE_LIB:-/opt/maude}" LC_ALL=C.UTF-8
case "$VARIANT" in
  HARDENED|NAIVE_SCOPE|NAIVE_AUD|NAIVE_BINDING|STRICT_BINDING) ;;
  *) echo "Unknown variant: $VARIANT" >&2; exit 1 ;;
esac
echo "Variant: $VARIANT  ->  http://localhost:3001"
exec tamarin-prover interactive -D="$VARIANT" --port=3001 model/
