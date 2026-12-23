#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p tools
jar=tools/alloy-6.2.0.jar
check() {
  python3 - "$1" <<'PY'
import hashlib, pathlib, sys
digest = hashlib.sha256(pathlib.Path(sys.argv[1]).read_bytes()).hexdigest()
if digest != "6b8c1cb5bc93bedfc7c61435c4e1ab6e688a242dc702a394628d9a9801edb78d":
    sys.exit("Alloy 6.2.0 checksum mismatch")
PY
}
if [[ -f $jar ]]; then
  check "$jar"
else
  tmp=$(mktemp tools/alloy.XXXXXX)
  trap 'rm -f "$tmp"' EXIT
  curl --retry 3 -fsSL -o "$tmp" https://github.com/AlloyTools/org.alloytools.alloy/releases/download/v6.2.0/org.alloytools.alloy.dist.jar
  check "$tmp"
  mv "$tmp" "$jar"
fi
