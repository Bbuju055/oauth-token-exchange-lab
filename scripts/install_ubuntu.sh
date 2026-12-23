#!/usr/bin/env bash
# For a clean x86-64 Ubuntu 24.04 VM or the lab container.
set -euo pipefail
if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
  echo "Use the linux/amd64 Docker instructions in README.md." >&2
  exit 1
fi
if (( EUID != 0 )); then
  echo "Run with sudo on a clean VM." >&2
  exit 1
fi
for target in /opt/maude /usr/local/bin/{maude,tamarin-prover} /etc/profile.d/maude.sh; do
  if [[ -e $target || -L $target ]]; then
    echo "Already exists: $target. Leaving it alone." >&2
    exit 1
  fi
done
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends graphviz curl unzip ca-certificates libgmp10 libffi8 zlib1g python3 openjdk-17-jre-headless
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
curl --retry 3 -fsSL -o maude.zip https://github.com/maude-lang/Maude/releases/download/Maude3.5.1/Maude-3.5.1-linux-x86_64.zip
curl --retry 3 -fsSL -o tamarin.tar.gz https://github.com/tamarin-prover/tamarin-prover/releases/download/1.12.0/tamarin-prover-1.12.0-linux64-ubuntu.tar.gz
sha256sum -c <<'SUMS'
72ed1ca87e3b3d0dfc6ee1436baf154bf04c45ff97d521bec040c5e8dfc8f92c  maude.zip
201be06f469e47cff554df6ca93db8366fc2c69d70c61fcbd1370a1074b469c6  tamarin.tar.gz
SUMS
unzip -q maude.zip -d /opt/maude
chmod +x /opt/maude/maude
ln -s /opt/maude/maude /usr/local/bin/maude
export MAUDE_LIB=/opt/maude
echo 'export MAUDE_LIB=/opt/maude' > /etc/profile.d/maude.sh
tar xzf tamarin.tar.gz tamarin-prover
install -m 0755 tamarin-prover /usr/local/bin/tamarin-prover
tamarin-prover test
