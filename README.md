# Andromeda POS Flutter app

This is the local-first Flutter POS app being refactored from
`Andromeda_POS_Web` and `Andromeda_POS_API`. It is separate from the Employee
Tasks sample app in `android_app_builder/flutter_app`.

## Current scope

- Responsive, touch-friendly Material sign-in UI.
- First launch creates an owner account stored in the local JSON database;
  subsequent sign-in works offline.
- Passwords are stored as salted PBKDF2 hashes, not plaintext.
- Current milestone: local JSON persistence, first-run owner setup, sign-in,
  and a responsive dashboard shell. POS domain workflows are being ported next.

## Local JSON database

- On Linux/flutter-elinux: `$XDG_DATA_HOME/andromeda_pos/pos_data.json`, or
  `~/.local/share/andromeda_pos/pos_data.json` when `XDG_DATA_HOME` is unset.
- On Android: the app's private support directory.
- On Web: browser-local storage, scoped to the current browser profile/origin.
- Override the Linux/Android data directory with
  `--dart-define=POS_DATA_DIR=/path/to/writable/directory`.

The database has a schema version and MongoDB-style document IDs (`_id`) grouped
by collection. File writes use a temporary file followed by an atomic rename.

## Local checks

```bash
/home/mr_robot/.flutter/bin/flutter pub get
/home/mr_robot/.flutter/bin/flutter analyze
/home/mr_robot/.flutter/bin/flutter test
```

## Debug in the Android app toolbox

Run the toolbox container from this directory so this POS project is mounted at
`/workspace` (rather than using the toolbox's unrelated sample app):

```bash
cd /home/mr_robot/Desktop/Git2/embedded_devices/flutter_app
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter pub get
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter create --platforms=web --project-name=andromeda_pos .
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter pub get
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter run -d web-server
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter build apk --debug
```

For a connected USB device, pass its authorized ADB ID to Flutter:

```bash
/home/mr_robot/Desktop/Git2/android_app_builder/scripts/00_start_container flutter run -d <device-id>
```

The Android platform files are for toolbox-based development. The DWIN image
rebuild and flutter-elinux deployment still require a separately validated
Rockchip/DWIN build and packaging workflow.
