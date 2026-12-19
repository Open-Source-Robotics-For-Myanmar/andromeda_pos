#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_FILE="$SCRIPT_DIR/DMG10600C101-40WTCZOS-1.img"
DOWNLOAD_DIR="$(mktemp -d)"
ARCHIVE_FILE="$DOWNLOAD_DIR/dmg10600c101-40wtczos-1.rar"
FILE_ID="18lEa4L4oMoc9lOM2pg8887lc4DuG_inU"
DOWNLOAD_URL="https://drive.usercontent.google.com/download?id=$FILE_ID&export=download&confirm=t"

cleanup() {
  rm -rf "$DOWNLOAD_DIR"
}
trap cleanup EXIT

if [[ -f "$TARGET_FILE" ]]; then
  echo "Image already exists: $TARGET_FILE"
  exit 0
fi

echo "Downloading Debian image archive..."
if command -v curl >/dev/null 2>&1; then
  curl -L --fail --retry 3 --output "$ARCHIVE_FILE" "$DOWNLOAD_URL"
elif command -v wget >/dev/null 2>&1; then
  wget -O "$ARCHIVE_FILE" "$DOWNLOAD_URL"
else
  echo "Error: curl or wget is required." >&2
  exit 1
fi

if [[ ! -s "$ARCHIVE_FILE" ]]; then
  echo "Error: downloaded file is empty." >&2
  exit 1
fi

if command -v 7z >/dev/null 2>&1; then
  mkdir -p "$DOWNLOAD_DIR/extracted"
  7z x -y "-o$DOWNLOAD_DIR/extracted" "$ARCHIVE_FILE" >/dev/null
elif command -v unrar >/dev/null 2>&1; then
  mkdir -p "$DOWNLOAD_DIR/extracted"
  unrar x -y "$ARCHIVE_FILE" "$DOWNLOAD_DIR/extracted/" >/dev/null
else
  echo "Error: Install an RAR extractor first: sudo apt install p7zip-rar unrar" >&2
  exit 1
fi

IMAGE_FILE="$(find "$DOWNLOAD_DIR/extracted" -type f -iname 'DMG10600C101-40WTCZOS-1.img' -print -quit)"
if [[ -z "$IMAGE_FILE" ]]; then
  echo "Error: DMG10600C101-40WTCZOS-1.img was not found in the archive." >&2
  exit 1
fi

mv "$IMAGE_FILE" "$TARGET_FILE"
echo "Image ready: $TARGET_FILE"
