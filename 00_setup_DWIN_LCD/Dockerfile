# Andromeda POS container development environment (x86_64)
#
# Run 00_setup_DWIN_LCD/prepare_sdks.sh on the host before building.
#   - Flutter SDK 3.50.0 / Dart 3.14.0 for web builds and Chrome debugging
#   - flutter-elinux 3.50.0 for Embedded Linux (ARM64/GBM) builds
#   - clang, lld, cmake, ninja, pkg-config and host packages needed by eLinux
#   - Google Chrome stable + wrapper for Flutter's "chrome" device
#   - Android platform-tools (adb) for deployment to the target device
#
# The project itself is not copied into the image. Mount flutter_app at runtime.

FROM --platform=linux/amd64 ubuntu:22.04

ARG DEBIAN_FRONTEND=noninteractive
ARG UID=1000
ARG GID=1000
ARG FLUTTER_VERSION=3.50.0
ARG FLUTTER_REVISION=ab2912035e160d9cad6306df307576da6128ebdb
ARG FLUTTER_ELINUX_VERSION=3.50.0
ARG FLUTTER_ELINUX_REVISION=b6644ab1c0afb3747433a805bc0887c786d9def9
ARG CHROME_DEB_URL=https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
ARG ANDROID_PLATFORM_TOOLS_URL=https://dl.google.com/android/repository/platform-tools-latest-linux.zip

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    TZ=UTC \
    HOME=/home/dev \
    PUB_CACHE=/home/dev/.pub-cache \
    FLUTTER_SUPPRESS_ANALYTICS=true \
    CHROME_EXECUTABLE=/usr/local/bin/google-chrome \
    PATH=/opt/flutter-elinux/bin:/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:/opt/android-sdk/platform-tools:/home/dev/.pub-cache/bin:${PATH}

# 1. Host packages, eLinux build toolchain and Google Chrome.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash \
      ca-certificates \
      curl \
      git \
      wget \
      unzip \
      zip \
      tar \
      xz-utils \
      file \
      locales \
      python3 \
      sudo \
      build-essential \
      clang \
      lld \
      cmake \
      ninja-build \
      pkg-config \
      libegl1-mesa-dev \
      libgles2-mesa-dev \
      libgl1-mesa-dri \
      fuse2fs \
      e2fsprogs \
      dbus-x11 \
      fonts-liberation \
      fonts-noto-core \
      fonts-noto-color-emoji \
 && curl -fsSL "${CHROME_DEB_URL}" -o /tmp/google-chrome.deb \
 && apt-get install -y --no-install-recommends /tmp/google-chrome.deb \
 && rm -f /tmp/google-chrome.deb \
 && rm -rf /var/lib/apt/lists/*

# Chrome has to work inside a container (root/no-sandbox and small /dev/shm).
RUN printf '%s\n' \
      '#!/bin/sh' \
      'exec /usr/bin/google-chrome-stable --no-sandbox --disable-dev-shm-usage "$@"' \
      > /usr/local/bin/google-chrome \
 && chmod 0755 /usr/local/bin/google-chrome \
 && /usr/local/bin/google-chrome --version

# 2. Non-root user matching the host UID/GID.
RUN set -eux; \
    test "${UID}" -ne 0; \
    test "${GID}" -ne 0; \
    if getent passwd "${UID}" >/dev/null; then \
      existing_user="$(getent passwd "${UID}" | cut -d: -f1)"; \
      if [ "${existing_user}" != "dev" ]; then \
        userdel -f "${existing_user}" || true; \
        rm -rf "/home/${existing_user}"; \
      fi; \
    fi; \
    if getent group "${GID}" >/dev/null; then \
      existing_group="$(getent group "${GID}" | cut -d: -f1)"; \
      if [ "${existing_group}" != "dev" ]; then groupdel "${existing_group}" || true; fi; \
    fi; \
    getent group "${GID}" >/dev/null || groupadd --gid "${GID}" dev; \
    getent passwd "${UID}" >/dev/null || \
      useradd --uid "${UID}" --gid "${GID}" --home-dir /home/dev --create-home --shell /bin/bash dev; \
    mkdir -p \
      /opt/flutter \
      /opt/flutter-elinux \
      /opt/android-sdk \
      /workspace \
      /home/dev/.pub-cache \
      /home/dev/.config \
      /home/dev/.cache; \
    chown -R "${UID}:${GID}" \
      /opt/flutter \
      /opt/flutter-elinux \
      /opt/android-sdk \
      /workspace \
      /home/dev; \
    echo 'dev ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/dev; \
    chmod 0440 /etc/sudoers.d/dev

# 3. Android platform-tools (adb) for the later device deployment.
RUN curl -fsSL "${ANDROID_PLATFORM_TOOLS_URL}" -o /tmp/platform-tools.zip \
 && unzip -q /tmp/platform-tools.zip -d /opt/android-sdk \
 && rm -f /tmp/platform-tools.zip \
 && chown -R dev:dev /opt/android-sdk \
 && adb version

USER dev

# 4. Import the host-prepared SDKs and rebuild package paths inside the image.
COPY --chown=dev:dev 00_setup_DWIN_LCD/.sdk/pub-cache/ /home/dev/.pub-cache/
COPY --chown=dev:dev 00_setup_DWIN_LCD/.sdk/flutter/ /opt/flutter/
RUN --network=none set -eux; \
    test "$(git -C /opt/flutter rev-parse HEAD)" = "${FLUTTER_REVISION}"; \
    test "$(git -C /opt/flutter describe --tags --exact-match)" = "${FLUTTER_VERSION}"; \
    cd /opt/flutter/packages/flutter_tools; \
    dart pub get --offline --enforce-lockfile; \
    flutter config --no-analytics; \
    flutter config --enable-web; \
    flutter --version; \
    flutter precache --web; \
    test -d /opt/flutter/bin/cache/flutter_web_sdk

# 5. flutter-elinux (pinned) and its Embedded Linux engine artifacts.
#    The relative symlink from prepare_sdks.sh reuses /opt/flutter.
COPY --chown=dev:dev 00_setup_DWIN_LCD/.sdk/flutter-elinux/ /opt/flutter-elinux/
RUN --network=none set -eux; \
    test "$(git -C /opt/flutter-elinux rev-parse HEAD)" = "${FLUTTER_ELINUX_REVISION}"; \
    test "$(git -C /opt/flutter-elinux describe --tags --exact-match)" = "${FLUTTER_ELINUX_VERSION}"; \
    test "$(head -n 1 /opt/flutter-elinux/bin/internal/flutter.version)" = "${FLUTTER_REVISION}"; \
    test "$(readlink -f /opt/flutter-elinux/flutter)" = /opt/flutter; \
    cd /opt/flutter-elinux; \
    FLUTTER_ROOT=/opt/flutter dart pub get --offline --enforce-lockfile; \
    flutter-elinux --version; \
    flutter-elinux precache --elinux; \
    test -x /opt/flutter-elinux/flutter/bin/cache/artifacts/engine/elinux-arm64-release/linux-x64/gen_snapshot; \
    test -f /opt/flutter-elinux/flutter/bin/cache/artifacts/engine/elinux-arm64-release/libflutter_elinux_gbm.so

WORKDIR /workspace
CMD ["bash"]
