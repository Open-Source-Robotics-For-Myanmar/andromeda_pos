#!/usr/bin/env bash
# Prepare the Linux x64 SDKs outside Docker, where GitHub and pub.dev resolve.
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p .sdk
cd .sdk
export FLUTTER_SUPPRESS_ANALYTICS=true
export PUB_CACHE="$PWD/pub-cache"

if [[ ! -f platform-tools.zip ]]; then
    curl -fsSL --retry 3 https://dl.google.com/android/repository/platform-tools-latest-linux.zip \
        -o platform-tools.zip.part
    unzip -tq platform-tools.zip.part
    mv platform-tools.zip.part platform-tools.zip
fi

prepare_checkout() {
    local name=$1 url=$2 revision=$3
    if [[ ! -e "$name" ]]; then
        git clone --depth 1 --branch 3.50.0 "$url" "$name"
    fi
    if [[ ! -d "$name/.git" || "$(git -C "$name" rev-parse HEAD)" != "$revision" ]]; then
        echo "Expected $revision in $PWD/$name. Check the existing checkout." >&2
        exit 1
    fi
}

prepare_checkout flutter https://github.com/flutter/flutter.git ab2912035e160d9cad6306df307576da6128ebdb
prepare_checkout flutter-elinux https://github.com/flutter-elinux/flutter-elinux.git b6644ab1c0afb3747433a805bc0887c786d9def9

# Both launchers use the same Flutter revision. The relative link also works in /opt.
test "$(head -n 1 flutter-elinux/bin/internal/flutter.version)" = "$(git -C flutter rev-parse HEAD)"
if [[ ! -L flutter-elinux/flutter ]]; then
    ln -sT ../flutter flutter-elinux/flutter
fi
test "$(readlink flutter-elinux/flutter)" = ../flutter

flutter/bin/flutter --version
flutter/bin/flutter precache --web
flutter-elinux/bin/flutter-elinux --version
flutter-elinux/bin/flutter-elinux precache --elinux
