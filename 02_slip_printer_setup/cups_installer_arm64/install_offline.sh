#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "$(id -u)" -ne 0 ]; then
  echo "sudo နဲ့ run ပါ: sudo $0"
  exit 1
fi

if [ "$(uname -m)" != "aarch64" ]; then
  echo "သတိပေးချက်: ဒီ folder ထဲက .deb တွေက arm64/all အတွက်ပါ။ လက်ရှိ architecture: $(uname -m)"
fi

for f in Packages Packages.gz SHA256SUMS; do
  if [ ! -f "$DIR/$f" ]; then
    echo "Missing required file: $DIR/$f"
    exit 1
  fi
done

echo "== Verifying package checksums =="
(cd "$DIR" && sha256sum -c --quiet SHA256SUMS)

TMP="$(mktemp -d /tmp/cups-offline.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p \
  "$TMP/etc/apt.conf.d" \
  "$TMP/etc/sources.list.d" \
  "$TMP/state/lists/partial" \
  "$TMP/cache/archives/partial"

cat > "$TMP/etc/sources.list" <<EOF
deb [trusted=yes] file:$DIR ./
EOF

cat > "$TMP/apt.conf" <<EOF
Dir::Etc::sourcelist "$TMP/etc/sources.list";
Dir::Etc::sourceparts "$TMP/etc/sources.list.d";
Dir::Etc::parts "$TMP/etc/apt.conf.d";
Dir::State "$TMP/state";
Dir::State::status "/var/lib/dpkg/status";
Dir::Cache "$TMP/cache";
Acquire::Languages "none";
APT::Get::List-Cleanup "0";
APT::Install-Recommends "0";
APT::Install-Suggests "0";
EOF

export APT_CONFIG="$TMP/apt.conf"

echo "== Reading local offline repository =="
apt-get update

echo "== Installing CUPS packages offline =="
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  cups cups-client cups-filters libcupsimage2

echo "== Starting CUPS =="
if command -v systemctl >/dev/null 2>&1; then
  systemctl enable cups >/dev/null 2>&1 || true
  systemctl restart cups || true
fi

echo "== Installed versions =="
dpkg-query -W -f='${Package} ${Version} (${Architecture})\n' \
  cups cups-client cups-filters libcupsimage2 libcups2

echo "== Done =="
