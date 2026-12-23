#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE_DIR="$ROOT_DIR/build/elinux/arm64/release/bundle"
SERVICE_FILE="$ROOT_DIR/00_setup_dwin_lcd_device/andromeda-pos.service"
REMOTE_BUNDLE="/tmp/andromeda_pos_bundle.tar"
REMOTE_BACKUP="/tmp/andromeda_pos_backup.tar"

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

for command in adb tar sha256sum grep awk tr date ls; do
  command -v "$command" >/dev/null 2>&1 || die "Required command not found: $command"
done

[[ -t 0 ]] || die "Run this script in a terminal so it can ask for the device IP."
read -r -p "ADB device IP (for example 192.168.1.10 or 192.168.1.10:5555): " adb_address
[[ -n "$adb_address" ]] || die "ADB device IP is required."

if [[ "$adb_address" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}(:[0-9]{1,5})?$ ]]; then
  host="${adb_address%%:*}"
  for octet in ${host//./ }; do
    ((10#$octet <= 255)) || die "Invalid IPv4 address: $host"
  done
  if [[ "$adb_address" == *:* ]]; then
    port="${adb_address##*:}"
    ((10#$port >= 1 && 10#$port <= 65535)) || die "Invalid ADB port: $port"
    serial="$adb_address"
  else
    serial="$adb_address:5555"
  fi
else
  die "Enter an IPv4 address, optionally followed by :port."
fi

[[ -x "$BUNDLE_DIR/andromeda_pos" ]] || die "Release executable is missing: $BUNDLE_DIR/andromeda_pos"
font_dir="$BUNDLE_DIR/data/flutter_assets/assets/fonts"
[[ -f "$font_dir/NotoSansMyanmarUI-Regular.otf" ]] || die "Myanmar regular font is missing."
[[ -f "$font_dir/NotoSansMyanmarUI-Bold.otf" ]] || die "Myanmar bold font is missing."
grep -q NotoSansMyanmar "$BUNDLE_DIR/data/flutter_assets/FontManifest.json" ||
  die "Myanmar fonts are not declared in FontManifest.json."
[[ -f "$SERVICE_FILE" ]] || die "Systemd service file is missing: $SERVICE_FILE"

printf 'Release bundle and Myanmar fonts verified.\n'

local_bundle="$(mktemp "${TMPDIR:-/tmp}/andromeda_pos_bundle.XXXXXX.tar")"
cleanup() {
  rm -f -- "$local_bundle"
}
trap cleanup EXIT

printf 'Connecting to %s...\n' "$serial"
adb disconnect "$serial" >/dev/null 2>&1 || true
adb connect "$serial"
device_state="$(adb -s "$serial" get-state 2>/dev/null)" ||
  die "Could not connect to $serial."
[[ "$device_state" == device ]] || die "ADB device state is '$device_state', expected 'device'."

remote_identity="$(adb -s "$serial" shell id)" ||
  die "Could not run a shell command on the device."
[[ "$remote_identity" == *"uid=0(root)"* ]] ||
  die "The device shell must be root; received: $remote_identity"
printf 'Connected to root device %s.\n' "$serial"

tar -C "$BUNDLE_DIR" -cf "$local_bundle" .
printf 'Bundle archive: '
ls -lh "$local_bundle"
adb -s "$serial" push "$local_bundle" "$REMOTE_BUNDLE"

printf 'Stopping existing service and installing the bundle...\n'
adb -s "$serial" shell "systemctl stop andromeda-pos.service 2>/dev/null || true"
adb -s "$serial" shell "set -e
  rm -rf /opt/andromeda_pos.new
  mkdir -p /opt/andromeda_pos.new
  tar -xf '$REMOTE_BUNDLE' -C /opt/andromeda_pos.new

  if [ -d /opt/andromeda_pos/lib ]; then
    for library in /opt/andromeda_pos/lib/libstdc++*; do
      [ -e \"\$library\" ] || continue
      cp -a \"\$library\" /opt/andromeda_pos.new/lib/
    done
  fi
  if [ -d /opt/andromeda_pos/licenses ]; then
    cp -a /opt/andromeda_pos/licenses /opt/andromeda_pos.new/
  fi

  chown -R root:root /opt/andromeda_pos.new
  chmod 0755 /opt/andromeda_pos.new/andromeda_pos

  rm -rf /opt/andromeda_pos.old
  if [ -d /opt/andromeda_pos ]; then
    mv /opt/andromeda_pos /opt/andromeda_pos.old
  fi
  mv /opt/andromeda_pos.new /opt/andromeda_pos
  rm -rf /opt/andromeda_pos.old '$REMOTE_BUNDLE'
"

verify_checksum() {
  local relative_path="$1"
  local host_hash device_hash
  host_hash="$(sha256sum "$BUNDLE_DIR/$relative_path" | awk '{print $1}')"
  device_hash="$(
    adb -s "$serial" shell "sha256sum '/opt/andromeda_pos/$relative_path'" |
      awk '{print $1}' |
      tr -d '\r'
  )"
  [[ -n "$device_hash" && "$host_hash" == "$device_hash" ]] ||
    die "Checksum mismatch for $relative_path (host $host_hash, device $device_hash)."
  printf 'Checksum OK: %s\n' "$relative_path"
}

printf 'Verifying deployed files...\n'
verify_checksum "lib/libapp.so"
verify_checksum "data/flutter_assets/AssetManifest.bin"
verify_checksum "data/flutter_assets/assets/fonts/NotoSansMyanmarUI-Regular.otf"

printf 'Preparing persistent data directory...\n'
adb -s "$serial" shell "set -e
  mkdir -p /userdata/andromeda_pos
  chown -R linaro:linaro /userdata/andromeda_pos
  chmod 0755 /userdata/andromeda_pos
  df -h /userdata
  ls -la /userdata/andromeda_pos
"

backup_name="andromeda_pos_backup_$(date +%Y%m%d_%H%M%S)_$$.tar"
printf 'Saving current device data to %s...\n' "$backup_name"
adb -s "$serial" shell \
  "rm -f '$REMOTE_BACKUP' && tar -C /userdata/andromeda_pos -cf '$REMOTE_BACKUP' ."
adb -s "$serial" pull "$REMOTE_BACKUP" "$ROOT_DIR/$backup_name"
adb -s "$serial" shell "rm -f '$REMOTE_BACKUP'"

printf 'Pushing systemd service file...\n'
adb -s "$serial" push "$SERVICE_FILE" /tmp/andromeda-pos.service

printf 'Starting and checking the service...\n'
adb -s "$serial" shell "set -e
  systemctl start andromeda-pos.service
  systemctl is-active andromeda-pos.service
"
adb -s "$serial" shell 'systemctl status andromeda-pos.service --no-pager -l'
adb -s "$serial" shell 'journalctl -u andromeda-pos.service -b --no-pager -n 80'
adb -s "$serial" shell 'pgrep -a andromeda_pos || true'

printf '\nDeployment completed successfully. Device backup: %s\n' "$backup_name"