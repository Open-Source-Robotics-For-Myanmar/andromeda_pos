# Andromeda POS Flutter app

This is the local-first Flutter POS app being refactored from
`Andromeda_POS_Web` and `Andromeda_POS_API`. It is separate from the Employee
Tasks sample app in `android_app_builder/flutter_app`.

## Current scope

- Responsive, touch-friendly Material UI for phone, tablet, and desktop widths.
- Local-first POS workflows backed entirely by the on-device JSON database:
  - Cashier search, category filter, cart, payment method, checkout, and receipt.
  - Products with cost/sale price, unit, brand, categories, suppliers, opening
    stock, stock adjustments, stock movement history and reusable Gallery photos.
    Price and quantity fields accept both Myanmar and Western digits.
  - Categories, brands, and suppliers CRUD with reference protection.
  - Sales & vouchers with daily/monthly/yearly filtering, totals, profit, and
    receipt review.
  - Expenses with monthly filtering and totals.
  - Store settings and owner/staff user management.
- First launch creates an owner account locally; subsequent sign-in works
  offline. Passwords are stored as salted PBKDF2 hashes, not plaintext.
- Checkout is written atomically: sale, sale items, product stock decrements,
  and stock-out movements are committed in one durable database write.
- In-app floating on-screen keyboard (Gboard-style) with movable panel,
  English QWERTY, Myanmar Unicode tap layout (consonants, medials, vowels,
  tones, asat, digits and punctuation), symbols page, shift, backspace, Enter,
  space, period, minimize/restore, and saved language, size and position.

## Floating Myanmar Unicode + English keyboard

`lib/widgets/floating_keyboard.dart` provides `FloatingKeyboardHost`, wired
through `MaterialApp.builder` in `lib/app.dart`. It has no platform IME, X11,
Wayland, or LightDM dependency, so it works with the flutter-elinux GBM
runtime used on the RK3568 Debian device:

- Appears automatically when an editable text field gets focus and hides when
  focus leaves the field.
- Toggle between **English** (QWERTY) and **မြန်မာ** in the toolbar. The
  Myanmar layout uses a compact four-row arrangement based on the
  [Unicode CLDR Myanmar keyboard](https://www.unicode.org/cldr/charts/43/keyboards/layouts/my.html).
  Tap Shift or hold a key for alternate characters. The keyboard accepts a
  leading ေ at the start of a syllable, including sequences like ေ + က + ျ
  which produce ကျေ. Use `?123` for symbols and both digit sets. Numeric
  fields open on that page automatically.
- Drag the toolbar to move the panel. Drag the upper-right diagonal arrows
  right and up to enlarge it, left and down to shrink it. Default sizes on
  a 1024×600 display are 416×224 for English and 416×264 for Myanmar.
  Resizing sets a common size for both languages. Focusing a covered field
  moves or temporarily shortens the panel without changing the saved size.
- The panel stores language, manual position and size in `keyboard_prefs.json`
  beside the database on Linux and Android, or in browser preferences on web.
  Minimize to reach other controls. Tap the keyboard pill to restore it.
- Insertion replaces the current selection and inserts at the cursor using
  `EditableTextState.userUpdateTextEditingValue`, so all existing POS fields
  (login, products, customers/suppliers, settings, dialogs, etc.) receive
  typed text without per-field wiring.
- `NotoSansMyanmarUI-Regular.otf` and `NotoSansMyanmarUI-Bold.otf` (Noto Sans
  Myanmar UI, SIL Open Font License) are bundled under `assets/fonts` and set
  as the theme fallback so Myanmar Unicode renders even though the Debian
  device image has no Myanmar system font installed.

The keyboard is covered by `test/floating_keyboard_test.dart` (English and
Myanmar typing, Unicode insertion, selection replacement, backspace, symbols,
Enter, drag/clamp, minimize/restore, focus retention, and 1024x600 layout).

## Product Gallery and USB webcam

- Open **Gallery → Camera → Take photo** to save a picture. Tap a thumbnail
  to view it at full size. In **Add product** or **Edit product**, choose
  **Gallery** to reuse a picture or **Camera** to take and attach one directly.
  Removing the attachment leaves the photo in Gallery. Photos are optional.
- Captures are JPEG files under `gallery/` next to `pos_data.json`. Back up
  the entire directory including the photos. The product stores a relative
  reference. Existing URL or path values are preserved on edit but do not
  render as Gallery photos.
- Camera capture targets Linux / flutter-elinux. Use a V4L2 USB webcam with
  access to `/dev/video*` for the app user. GStreamer supplies the live preview
  and JPEG encoder. On Debian the packages are `gstreamer1.0-tools`,
  `gstreamer1.0-plugins-base` and `gstreamer1.0-plugins-good`. Use the camera
  selector if multiple video nodes appear. After connecting a webcam, press
  **Retry** or refresh the device list.

## Device settings and database backups

Use an email address or username to sign in. Usernames ignore case and
default to the account name. If older accounts share a name, sign in by email
and assign distinct usernames under **Users**.

The kiosk header shows local device time and the message from **Settings →
Store profile → Header scrolling message**. Owners can leave it blank to
hide the message. Flutter draws the planet logo in `lib/widgets/store_logo.dart` using
the original `00_setup_dwin_lcd_device/logo.png` as the design reference.
Tap a dashboard total to open its records. The two stock alerts open Products
with the corresponding filter selected.

Staff and owners can change their own password, create backups, and schedule
daily backups. Only owners can edit the store profile, manage accounts,
download browser backups and restore a database.

Anyone signed in can turn **Settings → On-screen keyboard** off when using a
physical keyboard. This also affects sign-in and persists across restarts.
The saved keyboard language, size and position stay intact.

Open **Settings → Database backups**. On the 1024×600 terminal use the gear
beside the clock. Backup files contain sensitive account and sales data.

- On Linux and Android, **Back up now** writes a JSON snapshot to the
  `json_backup/` folder next to the live database.
  A filename such as `pos_2026-12-19_18-00-00.000-a41f32dd.json` uses
  device-local time. Each file includes accounts and their password hashes.
  New Linux files have mode 0600.
- On web, the latest seven snapshots are kept in browser storage for the
  current origin, subject to browser quota. Use **Download latest** for an
  external JSON copy. Clearing site data removes local backups and the schedule.
- Enable **Daily backup** and select a local time. To reschedule, choose
  **Change time**. The scheduler runs while the app is open, including the
  sign-in screen. One overdue backup runs at the next launch. The schedule
  lives in `backup_schedule.json` beside the live database on native devices.
- **Restore database** lists local snapshots. Linux also reads existing
  backups from `/tmp/json_backup/`.
  Select a trusted file and confirm replacement. The app checks the database
  structure and owner account and saves a separate copy of the current
  database before replacing it. Sign in with credentials from the restored
  database. Device preferences and the schedule are unchanged.
- Copy important backups to another device. The database includes Gallery references only. Keep a
  separate copy of the `gallery/` directory for migration or disaster recovery.

## Local JSON database

- On Linux/flutter-elinux: `$XDG_DATA_HOME/andromeda_pos/pos_data.json`, or
  `~/.local/share/andromeda_pos/pos_data.json` when `XDG_DATA_HOME` is unset.
- On Android: the app's private support directory.
- On Web: browser-local storage, scoped to the current browser profile/origin.
- Override the Linux/Android data directory with
  `--dart-define=POS_DATA_DIR=/path/to/writable/directory`.

The database has a schema version and MongoDB-style document IDs (`_id`) grouped
by collection. File writes use a temporary file followed by an atomic rename.
Collections are `users`, `products`, `categories`, `brands`, `suppliers`,
`stock_movements`, `sales`, `sale_items`, `expenses`, `settings`, and `photos`.
Dates are stored as UTC ISO-8601 strings. To migrate to MongoDB later, map each
collection name directly to a MongoDB collection, keep `_id` as the document
key, and replace `PosRepository` with a Mongo-backed implementation; the UI and
`PosService` business rules stay unchanged.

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
cd /home/mr_robot/Desktop/Git2/andromeda_pos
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

The Android platform files are for toolbox-based development. The Linux
flutter-elinux build and RK3568 image packaging workflow are described below;
they have not been validated on DWIN hardware yet.

## Deploy to RK3568 Debian device via ADB

See [02_DEPLOY_ADB.md](02_DEPLOY_ADB.md) for the step-by-step ADB deployment guide:
connecting to the device over ADB, pushing the ARM64 GBM release bundle,
installing the systemd service, disabling LightDM/Xorg and switching the boot
target to `multi-user.target` so the Flutter POS app starts directly on boot.
It also covers other Linux devices with different desktop environments and
kernels, plus minimal kernel + shell devices without a desktop environment
(architecture/libc checks, runtime libraries, kernel DRM/GBM/GPU requirements,
data directory, permissions, and OpenRC/SysV/BusyBox autostart).

## flutter-elinux setup (Linux / ARM64)

Step-by-step guides:

- [00_setup_dwin_lcd_device/03_setup_dev_environment.md](00_setup_dwin_lcd_device/03_setup_dev_environment.md) —
  host packages, `flutter-elinux` setup, target sysroot preparation, manual
  ARM64 GBM build, and common errors.
- [00_setup_dwin_lcd_device/04_using_container_dev_environment.md](00_setup_dwin_lcd_device/04_using_container_dev_environment.md) —
  building the Docker development container image.
- [01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md](01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md) —
  extracting the RK3568 target sysroot from
  `00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img`.
- [01_use_dockerimages_to_build_flutterapp/02_build_flutter_arm64_project_using_dockerimage.md](01_use_dockerimages_to_build_flutterapp/02_build_flutter_arm64_project_using_dockerimage.md) —
  building the ARM64 GBM release bundle with Docker.

The RK3568 Debian target uses `flutter-elinux` with the **GBM** backend (direct
DRM/GBM rendering, no desktop environment, Wayland, or X11).

1. Prepare the SDKs and the target sysroot:

   ```bash
   cd /home/mr_robot/Desktop/Git2/andromeda_pos
   ./00_setup_dwin_lcd_device/prepare_sdks.sh
   ```

   `.sdk/` receives Flutter 3.50.0, `flutter-elinux`, platform-tools, and the
   pub cache. Extract `rootfs.img` from
   `00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img` into
   `00_setup_dwin_lcd_device/.sysroot/target` as described in the
   [sysroot preparation guide](01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md).

2. Generate the Linux project files if they are missing (`flutter_app/elinux/`
   is already checked in):

   ```bash
   export PATH="$PWD/00_setup_dwin_lcd_device/.sdk/flutter-elinux/bin:$PATH"
   flutter-elinux create --platforms=elinux .
   ```

3. Cross-compile for `aarch64-linux-gnu` against the DMG Debian 11 rootfs:

   ```bash
   TARGET_SYSROOT="$PWD/00_setup_dwin_lcd_device/.sysroot/target"

   flutter-elinux build elinux \
     --release \
     --target-arch=arm64 \
     --target-backend-type=gbm \
     --target-compiler-triple=aarch64-linux-gnu \
     --target-sysroot="$TARGET_SYSROOT" \
     --target-compiler-flags="--gcc-toolchain=$TARGET_SYSROOT/usr -fuse-ld=lld -L$TARGET_SYSROOT/usr/lib/gcc/aarch64-linux-gnu/10 -L$TARGET_SYSROOT/usr/lib/aarch64-linux-gnu -Wno-unused-command-line-argument" \
     --dart-define=POS_DATA_DIR=/userdata/andromeda_pos
   ```

   The DMG rootfs is Debian 11 Bullseye and already contains the GCC 10 C++
   headers, crt objects, and libraries (`g++-10`, `libstdc++-10-dev`,
   `libgcc-10-dev`), so no separate `cross-sysroot` is required. The same
   command can be run inside `romrobotics/flutter_elinux_builder:ubuntu22` with
   `.sysroot/target` mounted at `/opt/target-sysroot:ro` (see the
   [Docker build guide](01_use_dockerimages_to_build_flutterapp/02_build_flutter_arm64_project_using_dockerimage.md)).

   The bundle is written to `flutter_app/build/elinux/arm64/release/bundle/`
   and contains the `andromeda_pos` executable, `lib/libapp.so`,
   `lib/libflutter_elinux_gbm.so`, `lib/libflutter_engine.so`, and `data/`.

## Runtime integration and deployment (DMG RK3568 image)

Deploy the bundle over ADB following [02_DEPLOY_ADB.md](02_DEPLOY_ADB.md). The
app is installed at `/opt/andromeda_pos`; `00_setup_dwin_lcd_device/andromeda-pos.service`
runs it as `linaro` with `LD_LIBRARY_PATH=/opt/andromeda_pos/lib`,
`POS_DATA_DIR=/userdata/andromeda_pos`, and `--bundle=/opt/andromeda_pos`
(the runner requires the `--bundle` argument). The deployment guide masks the
desktop/LightDM display manager and switches the boot target to
`multi-user.target` so the POS app starts on boot. The JSON database is stored
at `/userdata/andromeda_pos/pos_data.json`, with `keyboard_prefs.json`,
`backup_schedule.json`, and `gallery/` beside it.

The DMG's Debian 11 Bullseye system `libstdc++.so.6` (6.0.28) already provides
`GLIBCXX_3.4.26`, so a separate bundled `libstdc++` is not required on this
image. The deployment swap script still preserves any existing bundled
`libstdc++` and licenses for older Debian 10 (Buster) devices.

## Updating the app and flashing a device

1. If the firmware image changes, re-extract `.sysroot/target` using
   [00_prepare_target_sysroot.md](01_use_dockerimages_to_build_flutterapp/00_prepare_target_sysroot.md).
2. Build the ARM64 GBM release bundle using the manual or Docker instructions
   above.
3. Deploy updates over ADB as described in [02_DEPLOY_ADB.md](02_DEPLOY_ADB.md);
   app updates do not require rebuilding a firmware image.
4. To write a fresh DMG image to a device in recovery mode, follow
   [00_setup_dwin_lcd_device/02_flashing_os.md](00_setup_dwin_lcd_device/02_flashing_os.md)
   (`upgrade_tool uf 00_setup_dwin_lcd_device/DMG10600C101-40WTCZOS-1.img`). The
   original `DMG10600C101-40WTCZOS-1.img` must remain unchanged (SHA-256
   `94e27d03919489c6f09acdb5b81a1818619af7d1563ba07154d0f4114dba8932`).
   No device has been flashed and DWIN display/touch/GPU runtime is still
   unverified.
